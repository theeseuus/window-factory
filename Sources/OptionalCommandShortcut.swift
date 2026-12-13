import AppKit

struct OptionalShortcutEnvelope: Codable {
  let version: Int
  let chord: ShortcutChord
}

enum OptionalCommand: String, CaseIterable {
  case newCodexWindow, tilingControls, emoji, fileSearch, keyboardViewer, sleep, sendLeft, sendRight
  var definition: ShortcutDefinition {
    switch self {
    case .newCodexWindow:
      return ShortcutDefinition(
        id: "codex.new-window", title: "New Codex Window", group: .library, index: 2,
        standard: ShortcutChord(key: 45, modifiers: ShortcutChord.hyper, name: "N"))
    case .tilingControls:
      return ShortcutDefinition(
        id: "tiling.controls", title: "Open / close Tiling controls", group: .library, index: 3,
        standard: ShortcutChord(key: 35, modifiers: ShortcutChord.hyper, name: "P"))
    case .sendLeft, .sendRight:
      let left = self == .sendLeft
      return ShortcutDefinition(id:left ? "spaces.send-left" : "spaces.send-right",
        title:left ? "Send to left desktop" : "Send to right desktop", group:.spaces,index:left ? 2 : 3,
        standard:ShortcutChord(key:left ? 123 : 124,modifiers:ShortcutChord.hyper | ShortcutChord.shift,name:left ? "←" : "→"))
    case .emoji: return ShortcutDefinition(id:"system.emoji",title:"Emoji & Symbols",group:.system,index:0,standard:ShortcutChord(key:106,modifiers:0,name:"F16"))
    case .fileSearch: return ShortcutDefinition(id:"system.file-search",title:"Search Files",group:.system,index:1,standard:ShortcutChord(key:3,modifiers:ShortcutChord.control|ShortcutChord.option,name:"F"))
    case .keyboardViewer: return ShortcutDefinition(id:"system.keyboard-viewer",title:"Keyboard Viewer",group:.system,index:2,standard:ShortcutChord(key:40,modifiers:ShortcutChord.control|ShortcutChord.option,name:"K"))
    case .sleep: return ShortcutDefinition(id:"system.sleep",title:"Sleep",group:.system,index:3,standard:ShortcutChord(key:1,modifiers:ShortcutChord.control|ShortcutChord.option,name:"S"))
    }
  }
  var preference: String {
    switch self {
    case .newCodexWindow: "codexNewWindowShortcut.v1"
    case .tilingControls: "tilingControlsShortcut.v1"
    case .sendLeft, .sendRight: "spaceCommand.\(rawValue).v1"
    default: "systemCommand.\(rawValue).v1"
    }
  }
  var slot: UInt32 { UInt32(Self.allCases.firstIndex(of:self)!) + 65 }
}

// Independent registrations keep an unavailable new default from disabling existing controls.
@MainActor
final class OptionalCommandShortcut {
  let command: OptionalCommand
  var definition: ShortcutDefinition { command.definition }
  private let defaults: UserDefaults, store: KeybindingStore
  private let others: () -> [ShortcutAssignment]
  private let live: Bool
  private var ownerEnabled = false
  private(set) var chord: ShortcutChord?
  private(set) var active = false
  private(set) var error: String?
  var action: (() -> Void)?
  var changed: (() -> Void)?
  var reserved: [ShortcutAssignment] { chord.map { [ShortcutAssignment(title: definition.title, chord: $0)] } ?? [] }
  init(
    command: OptionalCommand = .newCodexWindow, defaults: UserDefaults = .standard,
    store: KeybindingStore, live: Bool = true,
    others: @escaping () -> [ShortcutAssignment]
  ) {
    self.command = command
    self.defaults = defaults
    self.store = store
    self.live = live
    self.others = others
    if let data = defaults.data(forKey: command.preference) {
      do {
        let value = try JSONDecoder().decode(OptionalShortcutEnvelope.self, from: data)
        guard value.version == 1 else {
          throw FactoryError("Unknown \(definition.title) shortcut format.")
        }
        try validate(value.chord)
        chord = value.chord
      } catch {
        self.error =
          "\(definition.title) shortcut could not be loaded: \(error.localizedDescription)"
      }
    } else if let initial = defaultChord {
      do { try validate(initial); chord = initial }
      catch { self.error = error.localizedDescription }
    }
  }
  var defaultChord: ShortcutChord? { definition.group == .spaces ? definition.standard : nil }
  var canReset: Bool { chord != defaultChord || error != nil }
  private func validate(_ chord: ShortcutChord) throws {
    try ShortcutValidation.validateLocalCommand(chord)
    try ShortcutValidation.validate(
      store.overrides, additional: others() + [ShortcutAssignment(title: definition.title, chord: chord)])
  }
  private func register(_ chord: ShortcutChord?, enabled: Bool) throws {
    if live {
      var rollback: Int32 = 0
      let status = WFConfigureApplicationHotKey(
        command.slot, chord?.key ?? 0, chord?.modifiers ?? 0, enabled && chord != nil,
        { _, context in
          MainActor.assumeIsolated {
            let owner = Unmanaged<OptionalCommandShortcut>.fromOpaque(context).takeUnretainedValue()
            owner.action?()
          }
        }, Unmanaged.passUnretained(self).toOpaque(), &rollback)
      guard status == 0 else {
        if rollback != 0 { active = false }
        throw FactoryError(
          "\(definition.title) shortcut is unavailable (status \(status)). Previous settings were kept."
        )
      }
    }
    active = enabled && chord != nil
  }
  func set(_ requested: ShortcutChord?) throws {
    let value = requested ?? defaultChord
    let data: Data?
    if let value {
      try validate(value)
      data = value == defaultChord ? nil : try JSONEncoder().encode(OptionalShortcutEnvelope(version: 1, chord: value))
    } else {
      data = nil
    }
    try register(value, enabled: ownerEnabled)
    if let data {
      defaults.set(data, forKey: command.preference)
    } else {
      defaults.removeObject(forKey: command.preference)
    }
    chord = value
    error = nil
    changed?()
  }
  func setOwnerEnabled(_ enabled: Bool) throws {
    guard ownerEnabled != enabled else { return }
    if enabled, let chord { try validate(chord) }
    do {
      try register(chord, enabled: enabled)
      ownerEnabled = enabled
      if chord != nil { error = nil }
      changed?()
    } catch {
      // A failed Send default can be rebound while the rest of Spaces stays on.
      if definition.group == .spaces { ownerEnabled = enabled }
      self.error = error.localizedDescription
      changed?()
      throw error
    }
  }
  func stop() {
    try? register(nil, enabled: false)
    ownerEnabled = false
  }
}
