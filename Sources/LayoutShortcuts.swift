import AppKit

struct LayoutShortcutInfo: Codable {
    let name: String
    let chord: ShortcutChord
    let active: Bool
}

// Local preferences only. An imported catalog must never register a global shortcut.
@MainActor
final class LayoutShortcuts {
    private let defaults: UserDefaults
    private let store: KeybindingStore
    private let live: Bool
    private let preference = "layoutShortcuts.v1"
    private var bindings: [String:ShortcutChord] = [:]
    private var slots: [UInt32:String] = [:]
    private var enabled = false
    private(set) var failures: [String:String] = [:]
    var others: () -> [ShortcutAssignment] = { [] }
    var establish: ((String) -> Void)?
    var changed: (() -> Void)?

    init(defaults: UserDefaults, store: KeybindingStore, live: Bool) {
        self.defaults = defaults
        self.store = store
        self.live = live
    }

    var info: [LayoutShortcutInfo] {
        bindings.keys.sorted { $0.localizedStandardCompare($1) == .orderedAscending }.map {
            LayoutShortcutInfo(name:$0,chord:bindings[$0]!,active:enabled && slots.values.contains($0))
        }
    }
    var reserved: [ShortcutAssignment] {
        bindings.map { ShortcutAssignment(title:"Establish " + $0.key,chord:$0.value) }
    }
    func chord(_ name: String) -> ShortcutChord? { bindings[name] }

    private func validate(_ chord: ShortcutChord, for name: String) throws {
        try ShortcutValidation.validateLocalCommand(chord)
        guard bindings[name] != nil || bindings.count < 64 else {
            throw FactoryError("All 64 layout shortcuts are in use.")
        }
        let draft = bindings.merging([name:chord]) { _,new in new }
        let assignments = draft.map { ShortcutAssignment(title:"Establish " + $0.key,chord:$0.value) }
        try ShortcutValidation.validate(store.overrides,additional:others() + assignments)
    }
    func load(names: Set<String>) throws {
        guard let data = defaults.data(forKey:preference) else { return }
        let saved = try JSONDecoder().decode([String:ShortcutChord].self,from:data)
        for name in saved.keys.sorted() where names.contains(name) {
            guard let chord = saved[name] else { continue }
            do {
                try validate(chord,for:name)
                bindings[name] = chord
            } catch { failures[name] = error.localizedDescription }
        }
    }

    private func register(_ value: ShortcutChord?, for name: String) throws {
        let previous = slots.first { $0.value == name }?.key
        if previous == nil && value == nil { return }
        guard let slot = previous ?? (73...136).first(where:{ slots[$0] == nil }) else {
            throw FactoryError("All 64 layout shortcuts are in use.")
        }
        if live {
            var rollback: Int32 = 0
            let status = WFConfigureApplicationHotKey(slot,value?.key ?? 0,value?.modifiers ?? 0,value != nil,
                { slot, context in
                    MainActor.assumeIsolated {
                        Unmanaged<LayoutShortcuts>.fromOpaque(context).takeUnretainedValue().invoke(slot)
                    }
                },Unmanaged.passUnretained(self).toOpaque(),&rollback)
            guard status == 0 else {
                if rollback != 0 {
                    slots[slot] = nil
                    failures[name] = "The old shortcut could not be restored."
                    changed?()
                }
                throw FactoryError("Shortcut unavailable for \(name) (status \(status)).")
            }
        }
        slots[slot] = value == nil ? nil : name
    }
    func invoke(_ slot: UInt32) {
        guard enabled, let name = slots[slot], bindings[name] != nil else { return }
        establish?(name)
    }
    func setEnabled(_ value: Bool) {
        enabled = value
        for (name,chord) in bindings {
            if slots.values.contains(name) == value { continue }
            do {
                try register(value ? chord : nil,for:name)
                failures[name] = nil
            } catch { failures[name] = error.localizedDescription }
        }
        changed?()
    }
    func set(_ value: ShortcutChord?, for name: String) throws {
        if let value { try validate(value,for:name) }
        var draft = bindings
        draft[name] = value
        let data = try JSONEncoder().encode(draft)
        try register(enabled ? value : nil,for:name)
        bindings = draft
        defaults.set(data,forKey:preference)
        failures[name] = nil
        changed?()
    }
    func renamed(_ old: String, to new: String) {
        guard old != new else { return }
        if let slot = slots.first(where:{ $0.value == old })?.key { slots[slot] = new }
        failures[new] = failures.removeValue(forKey:old)
        if let chord = bindings.removeValue(forKey:old) {
            bindings[new] = chord
            defaults.set(try? JSONEncoder().encode(bindings),forKey:preference)
        }
        changed?()
    }
}
