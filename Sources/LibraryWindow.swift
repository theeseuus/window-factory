import AppKit
import UniformTypeIdentifiers

@MainActor
final class PreviewView: NSView {
    var recipe: Recipe? { didSet { needsDisplay = true } }
    var aspectRatio: Double = 1.6 { didSet { needsDisplay = true } }
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.windowBackgroundColor.setFill(); bounds.fill()
        let canvas = LibraryPresentation.canvas(in:bounds,inset:12,aspect:aspectRatio)
        NSColor.separatorColor.setStroke(); NSBezierPath(rect:canvas).stroke()
        guard let recipe else { return }
        for (index,slot) in recipe.windows.enumerated() {
            let f = slot.frame
            let rect = NSRect(x:canvas.minX+f.x*canvas.width,y:canvas.minY+f.y*canvas.height,
                              width:f.w*canvas.width,height:f.h*canvas.height).intersection(canvas)
            guard !rect.isEmpty else { continue }
            NSColor.controlAccentColor.withAlphaComponent(0.12+Double(index%3)*0.06).setFill()
            let path = NSBezierPath(roundedRect:rect.insetBy(dx:1,dy:1),xRadius:3,yRadius:3)
            path.fill(); NSColor.controlAccentColor.setStroke(); path.stroke()
            (slot.appName as NSString).draw(in:rect.insetBy(dx:5,dy:5),withAttributes:[
                .font:NSFont.systemFont(ofSize:10),.foregroundColor:NSColor.labelColor])
        }
    }
}

@MainActor
final class LayoutTableView: NSTableView {
    var editName: ((Int) -> Void)?
    override func mouseDown(with event: NSEvent) {
        let index = row(at:convert(event.locationInWindow,from:nil))
        if !event.modifierFlags.contains(.control), index >= 0,
           let cell = view(atColumn:0,row:index,makeIfNecessary:false) as? LayoutRowView,
           !cell.nameLabel.isEditable, let editName, let recorder = cell.recorder {
            if recorder.bounds.contains(recorder.convert(event.locationInWindow,from:nil)) {
                recorder.start()
                return
            }
            let label = cell.nameLabel
            let point = label.convert(event.locationInWindow,from:nil)
            if label.bounds.contains(point), point.x <= label.intrinsicContentSize.width + 4 {
                editName(index)
                return
            }
        }
        super.mouseDown(with:event)
    }
    var menuForRow: ((Int) -> NSMenu?)?
    override func menu(for event: NSEvent) -> NSMenu? {
        menuForRow?(row(at:convert(event.locationInWindow,from:nil)))
    }
}

// The ring marks the keyboard destination. Keep the selected segment on the
// visible section until the user confirms, including with Keyboard Navigation off.
@MainActor
final class SectionControl: NSSegmentedControl {
    override var acceptsFirstResponder: Bool { isEnabled }
    var targetIndex = 0 {
        didSet { noteFocusRingMaskChanged() }
    }
    override func becomeFirstResponder() -> Bool {
        guard super.becomeFirstResponder() else { return false }
        targetIndex = selectedSegment == 0 ? 1 : 0
        return true
    }
    override var focusRingMaskBounds: NSRect {
        let width = bounds.width / 2
        let left = (targetIndex == 0) == (userInterfaceLayoutDirection == .leftToRight)
        return NSRect(x:left ? 0 : width,y:0,width:width,height:bounds.height).insetBy(dx:1,dy:1)
    }
    override func drawFocusRingMask() {
        NSBezierPath(roundedRect:focusRingMaskBounds,xRadius:6,yRadius:6).fill()
    }
}

@MainActor
final class LibraryWindow: NSObject, NSWindowDelegate, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate, NSMenuItemValidation {
    let window: NSWindow
    let store: LayoutStore
    let coordinator: Coordinator
    let preview: Bool
    let preferences: FactoryPreferences
    var layoutKeys: LayoutShortcuts?
    var shortcutBlocked: () -> Bool = { false }
    let layoutHUD = GeometryHUD()
    var nameEdit: (field: NSTextField, original: String)?
    var editingLayout: Bool { nameEdit != nil || ShortcutRecorder.current?.window === window }
    var onShortcuts: (() -> Void)?
    var onSettings: (() -> Void)?
    enum Section: String { case applications, layouts }
    private(set) var section: Section = .layouts
    let segments = SectionControl(labels:["Applications","Layouts"], trackingMode:.selectOne, target:nil, action:nil)
    let applications: ApplicationsView?
    private let layouts = NSStackView()
    let shortcutHints = NSTextField(labelWithString:"↑↓ Select   ↩ Restore   ⌘↩ Establish   ⌘N Capture   ⌘F Search   ⎋ Cancel/Close")
    let search = NSSearchField(), table = LayoutTableView(), drawing = PreviewView()
    let status = NSTextField(wrappingLabelWithString:"")
    let name = NSTextField(), nameLabel = NSTextField(labelWithString:"Layout name")
    let save = NSButton(title:"Save",target:nil,action:nil)
    let capture = NSButton(title:"Capture",target:nil,action:nil)
    let restore = NSButton(title:"Restore",target:nil,action:nil)
    let establish = NSButton(title:"Establish",target:nil,action:nil)
    let delete = NSButton(title:"Delete…",target:nil,action:nil)
    let cancel = NSButton(title:"Cancel",target:nil,action:nil)
    let shortcuts = NSButton(title:"Shortcuts…",target:nil,action:nil)
    var filtered: [Recipe] = [], frozen: Recipe?, task: Task<Void,Never>?, monitor: Any?
    private let naming = NSStackView()
    let quickLook = NSPopover()
    private var dragOrder: [String]?
    private let dragType = NSPasteboard.PasteboardType("local.windowfactory.layout-row")
    private var appIcons: [String:NSImage] = [:]
    var lastReceipt: Receipt?
    init(store: LayoutStore,registry: AdapterRegistry,preview: Bool,preferences: FactoryPreferences, launcher: ApplicationLauncher? = nil) {
        applications = launcher.map { ApplicationsView(launcher:$0) }
        self.store = store; self.coordinator = Coordinator(registry:registry); self.preview = preview; self.preferences = preferences
        window = NSWindow(contentRect:NSRect(x:0,y:0,width:620,height:560),
            styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
        super.init()
        window.title = preview ? "Window Factory — Preview" : "Window Factory"
        window.minSize = NSSize(width:560,height:440); window.delegate = self
        window.isReleasedWhenClosed = false
        // A summoned library belongs on the user's selected desktop. AppKit
        // otherwise activates the retained window's old Space on Dock reopen.
        window.collectionBehavior = [.moveToActiveSpace]
        search.placeholderString = "Search layouts or applications"; search.delegate = self
        let column = NSTableColumn(identifier:NSUserInterfaceItemIdentifier("layout"))
        column.title = "Layouts"; table.addTableColumn(column); table.headerView = nil
        table.rowHeight = 68; table.dataSource = self; table.delegate = self
        table.registerForDraggedTypes([dragType]); table.setDraggingSourceOperationMask(.move,forLocal:true)
        table.editName = { [weak self] row in self?.editLayoutName(row) }
        table.menuForRow = { [weak self] row in self?.contextMenu(for:row) }
        table.target = self; table.doubleAction = #selector(restoreLayout)
        let scroll = NSScrollView(); scroll.documentView = table; scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        let previewController = NSViewController(); previewController.view = drawing
        quickLook.contentViewController = previewController; quickLook.behavior = .semitransient
        scroll.setContentHuggingPriority(.defaultLow,for:.vertical)
        // Let the results shrink while naming a capture at the minimum window height.
        let preferredHeight = scroll.heightAnchor.constraint(greaterThanOrEqualToConstant:240)
        preferredHeight.priority = .defaultLow
        preferredHeight.isActive = true
        for (button,action) in [(capture,#selector(startCapture)),(restore,#selector(restoreLayout)),
                                (establish,#selector(establishLayout)),(delete,#selector(deleteLayout)),(save,#selector(saveCapture)),(cancel,#selector(cancelAction))] {
            button.target = self; button.action = action; button.bezelStyle = .rounded
        }
        let permission = NSButton(image:NSImage(systemSymbolName:"gearshape",accessibilityDescription:"Settings")!,target:self,action:#selector(openSettings))
        permission.bezelStyle = .inline; permission.toolTip = "Settings — ⌘,"; permission.setAccessibilityLabel("Settings")
        shortcuts.target = self; shortcuts.action = #selector(openShortcuts); shortcuts.bezelStyle = .inline
        shortcuts.image = NSImage(systemSymbolName:"keyboard",accessibilityDescription:"Keyboard Shortcuts")
        shortcuts.imagePosition = .imageOnly; shortcuts.setAccessibilityLabel("Keyboard Shortcuts")
        delete.image = NSImage(systemSymbolName:"trash",accessibilityDescription:"Delete layout")
        delete.imagePosition = .imageOnly; delete.bezelStyle = .inline; delete.setAccessibilityLabel("Delete layout")
        name.placeholderString = "Name the captured layout"; name.target = self; name.action = #selector(saveCapture)
        for view in [nameLabel,name,save,cancel] { naming.addArrangedSubview(view) }; naming.orientation = .horizontal
        name.widthAnchor.constraint(greaterThanOrEqualToConstant:180).isActive = true
        search.setContentHuggingPriority(.defaultLow,for:.horizontal)
        search.setContentCompressionResistancePriority(.defaultLow,for:.horizontal)
        for icon in [permission,shortcuts,delete] {
            icon.widthAnchor.constraint(equalToConstant:24).isActive = true
            icon.heightAnchor.constraint(equalToConstant:24).isActive = true
        }
        let spacer = NSView(); spacer.setContentHuggingPriority(.defaultLow,for:.horizontal)
        let footer = NSStackView(views:[permission,shortcuts,delete,spacer,capture,restore,establish]); footer.spacing = 12
        layouts.orientation = .vertical; layouts.alignment = .leading; layouts.spacing = 14
        for row in [search,scroll,naming,status,footer] { layouts.addArrangedSubview(row) }
        let content = window.contentView!
        var top = content.topAnchor
        if let applications {
            applications.openLayouts = { [weak self] in self?.select(.layouts) }
            applications.view.isHidden = true
            segments.segmentDistribution = .fillEqually
            segments.focusRingType = .exterior
            segments.selectedSegment = 1
            segments.target = self; segments.action = #selector(changeSection)
            segments.setAccessibilityLabel("Window Factory view")
            segments.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(segments)
            NSLayoutConstraint.activate([
                segments.centerXAnchor.constraint(equalTo:content.centerXAnchor),
                segments.topAnchor.constraint(equalTo:content.topAnchor,constant:12)
            ])
            top = segments.bottomAnchor
        }
        // Retain both lists so changing sections preserves layout selection and scroll position.
        for panel in [layouts, applications?.view].compactMap({ $0 }) {
            panel.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(panel)
            NSLayoutConstraint.activate([
                panel.leadingAnchor.constraint(equalTo:content.leadingAnchor,constant:16),
                panel.trailingAnchor.constraint(equalTo:content.trailingAnchor,constant:-16),
                panel.topAnchor.constraint(equalTo:top,constant:12),
                panel.bottomAnchor.constraint(equalTo:content.bottomAnchor,constant:-14)
            ])
        }
        for row in [search,scroll,status,footer] {
            row.widthAnchor.constraint(equalTo:layouts.widthAnchor).isActive = true
        }
        status.font = .systemFont(ofSize:12); status.textColor = .secondaryLabelColor
        monitor = NSEvent.addLocalMonitorForEvents(matching:[.keyDown,.leftMouseDown,.rightMouseDown]) { [weak self] event in
            let handled = MainActor.assumeIsolated {
                guard let self, event.window === self.window || (self.quickLook.isShown && event.window === self.drawing.window) else { return false }
                if event.type != .keyDown {
                    if let field = self.nameEdit?.field, !field.bounds.contains(field.convert(event.locationInWindow,from:nil)) {
                        self.finishRename(save:true)
                    }
                    return false
                }
                return self.handle(event)
            }
            return handled ? nil : event
        }
        applyPreferences(); reload()
        status.stringValue = preview ? "Preview only. Window operations and catalog changes are disabled."
            : "" + (AXIsProcessTrusted() ? "" : "Accessibility access is needed for capture and placement.")
        updateButtons()
    }
    var selected: Recipe? { filtered.indices.contains(table.selectedRow) ? filtered[table.selectedRow] : nil }
    var canNavigate: Bool {
        !editingLayout && task == nil && frozen == nil && window.attachedSheet == nil && NSApp.modalWindow == nil
    }
    @objc func changeSection() {
        select(segments.selectedSegment == 0 ? .applications : .layouts)
    }
    @discardableResult
    func select(_ destination: Section) -> Bool {
        defer { segments.selectedSegment = section == .applications ? 0 : 1 }
        guard canNavigate, destination == .layouts || applications != nil else { return false }
        quickLook.close()
        if destination == .applications && (section != destination || !window.isVisible) {
            applications?.prepareForSearch()
        }
        section = destination
        layouts.isHidden = section != .layouts
        applications?.view.isHidden = section != .applications
        if window.isKeyWindow || window.firstResponder === segments { focusSearch() }
        return true
    }
    @discardableResult
    func show(_ destination: Section = .layouts) -> Bool {
        // A closed capture must remain reachable without discarding its draft.
        if !canResumeCapture(destination) && !select(destination) { return false }
        if !window.isVisible { window.center() }
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
        if frozen != nil { window.makeFirstResponder(name) }
        else { focusSearch() }
        return true
    }
    private func canResumeCapture(_ destination: Section) -> Bool {
        destination == .layouts && section == .layouts && frozen != nil && task == nil &&
            window.attachedSheet == nil && NSApp.modalWindow == nil
    }
    func toggle(_ destination: Section) {
        if canResumeCapture(destination) { show(destination); return }
        let action = FactoryLaunchPolicy.libraryAction(visible:window.isVisible, key:window.isKeyWindow,
            active:NSApp.isActive, onActiveSpace:window.isOnActiveSpace, modal:!canNavigate,
            sameSection:section == destination)
        switch action {
        case .show: show(destination)
        case .close: window.close()
        case .ignore: break
        }
    }
    func applyPreferences() {
        window.level = preferences.keepLibraryOnTop ? .floating : .normal
        shortcutHints.isHidden = true
        let reference = ShortcutDefinition.all.first{$0.id == "library.1"}!
        shortcuts.title = ""; shortcuts.imagePosition = .imageOnly
        shortcuts.toolTip = "Keyboard Shortcuts — " + preferences.shortcuts.chord(reference).actionHint
        delete.toolTip = "Delete layout — ⌘⌫"
        updatePreviewAspect()
        capture.title = preferences.showShortcutHints ? "Capture  ⌘N" : "Capture"
        restore.title = preferences.showShortcutHints ? "Restore  ↩" : "Restore"
        establish.title = preferences.showShortcutHints ? "Establish  ⌘↩" : "Establish"
        save.title = preferences.showShortcutHints ? "Save  ↩" : "Save"
        cancel.title = preferences.showShortcutHints ? "Cancel  ⎋" : "Cancel"
    }
    @objc func toggleQuickLook() {
        if quickLook.isShown { quickLook.close(); window.makeFirstResponder(table); return }
        guard section == .layouts, task == nil, frozen == nil, let selected,window.isVisible else { return }
        drawing.recipe = selected; updatePreviewAspect()
        quickLook.contentSize = NSSize(width:480,height:456/drawing.aspectRatio+24)
        quickLook.show(relativeTo:table.rect(ofRow:table.selectedRow),of:table,preferredEdge:.maxX)
    }
    var focusedSection: Section? {
        guard window.firstResponder === segments, segments.isEnabled else { return nil }
        return segments.targetIndex == 0 ? .applications : .layouts
    }
    private var resultsHaveFocus: Bool {
        guard let responder = window.firstResponder else { return false }
        let field = section == .layouts ? search : applications?.search
        let list = section == .layouts ? table : applications?.table
        return responder === list || responder === field || responder === field?.currentEditor()
    }
    var canQuickLookFromKeyboard: Bool {
        section == .layouts && task == nil && frozen == nil && selected != nil &&
            (quickLook.isShown || window.firstResponder === table || (resultsHaveFocus && search.stringValue.isEmpty))
    }
    func updatePreviewAspect() {
        if let screen = window.screen ?? NSScreen.main { drawing.aspectRatio = screen.visibleFrame.width/screen.visibleFrame.height }
    }
    func windowDidChangeScreen(_ notification: Notification) { updatePreviewAspect(); if !editingLayout { table.reloadData() } }
    @objc func openShortcuts() { onShortcuts?() }
    @objc func openSettings() { onSettings?() }
    @objc func focusSearch() {
        guard canNavigate else { return }
        window.makeFirstResponder(section == .layouts ? search : applications?.search)
    }
    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        guard window.isKeyWindow, !editingLayout else { return false }
        if menuItem.action == #selector(focusSearch) { return canNavigate }
        guard section == .layouts else { return false }
        if menuItem.action == #selector(restoreLayout), !resultsHaveFocus { return false }
        if menuItem.action == #selector(showReport) { return true }
        guard task == nil && frozen == nil else { return false }
        switch menuItem.action {
        case #selector(startCapture): return capture.isEnabled
        case #selector(restoreLayout), #selector(establishLayout): return restore.isEnabled
        case #selector(renameLayout), #selector(recordLayoutShortcut): return !preview && selected != nil && layoutKeys != nil
        case #selector(deleteLayout): return !preview && selected != nil
        case #selector(moveLayoutUp): return canMoveSelectedLayout(-1)
        case #selector(moveLayoutDown): return canMoveSelectedLayout(1)
        case #selector(importLayouts), #selector(exportLayouts): return !preview
        default: return false
        }
    }
    func updateButtons() {
        let access = !preview && AXIsProcessTrusted(), idle = task == nil && frozen == nil
        segments.isEnabled = idle
        applications?.search.isEnabled = idle
        applications?.table.isEnabled = idle
        capture.isEnabled = access && idle; restore.isEnabled = access && idle && selected != nil
        establish.isEnabled = access && idle && selected != nil
        delete.isEnabled = !preview && idle && selected != nil
        naming.isHidden = frozen == nil && task == nil
        name.isHidden = frozen == nil; nameLabel.isHidden = frozen == nil; save.isHidden = frozen == nil
        save.isEnabled = !preview && frozen != nil && task == nil
        cancel.isHidden = task == nil && frozen == nil
        search.isEnabled = task == nil && frozen == nil
        status.isHidden = status.stringValue.isEmpty
        if quickLook.isShown {
            if task != nil || frozen != nil || selected == nil { quickLook.close() }
            else { quickLook.positioningRect = table.rect(ofRow:table.selectedRow) }
        }
        for row in 0..<table.numberOfRows {
            (table.view(atColumn:0,row:row,makeIfNecessary:false) as? LayoutRowView)?.setReorderingAvailable(canReorder)
        }
    }
    func contextMenu(for row: Int) -> NSMenu? {
        guard !preview, !editingLayout, task == nil, frozen == nil, filtered.indices.contains(row) else { return nil }
        table.selectRowIndexes(IndexSet(integer:row),byExtendingSelection:false)
        drawing.recipe = selected; updateButtons()
        let menu = NSMenu()
        for (title,action) in [("Restore",#selector(restoreLayout)),("Establish",#selector(establishLayout)),("Rename",#selector(renameLayout)),("Assign Shortcut",#selector(recordLayoutShortcut)),("Delete…",#selector(deleteLayout))] {
            if action == #selector(renameLayout) || action == #selector(deleteLayout) { menu.addItem(.separator()) }
            let item = menu.addItem(withTitle:title,action:action,keyEquivalent:"")
            item.target = self
        }
        return menu
    }
    func reload(select wanted: String? = nil) {
        let query = search.stringValue.trimmingCharacters(in:.whitespacesAndNewlines)
        filtered = LibraryPresentation.ordered(Array(store.catalog.recipes.values),savedOrder:preferences.layoutOrder,query:query)
        table.reloadData()
        if !filtered.isEmpty { table.selectRowIndexes(IndexSet(integer:filtered.firstIndex(where:{ $0.name == wanted }) ?? 0),byExtendingSelection:false) }
        drawing.recipe = selected; updateButtons()
    }
    var canReorder: Bool { !preview && !editingLayout && task == nil && frozen == nil && search.stringValue.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty }
    func moveLayout(_ name: String,to row: Int) -> Bool {
        guard canReorder,let order = LibraryPresentation.moving(filtered.map(\.name),name:name,to:row) else { return false }
        preferences.layoutOrder = order; reload(select:name); return true
    }
    func canMoveSelectedLayout(_ direction: Int) -> Bool {
        canReorder && [-1,1].contains(direction) && selected != nil && filtered.indices.contains(table.selectedRow+direction)
    }
    @discardableResult func moveSelectedLayout(_ direction: Int) -> Bool {
        guard canMoveSelectedLayout(direction),let name = selected?.name else { return false }
        let insertion = table.selectedRow + (direction>0 ? 2 : -1)
        guard moveLayout(name,to:insertion) else { return false }
        table.scrollRowToVisible(table.selectedRow); return true
    }
    @objc func moveLayoutUp() { moveSelectedLayout(-1) }
    @objc func moveLayoutDown() { moveSelectedLayout(1) }
    func tableView(_ tableView: NSTableView,pasteboardWriterForRow row: Int) -> NSPasteboardWriting? {
        guard canReorder,filtered.indices.contains(row) else { return nil }
        dragOrder = filtered.map(\.name)
        let item = NSPasteboardItem(); item.setString(filtered[row].name,forType:dragType); return item
    }
    func tableView(_ tableView: NSTableView,validateDrop info: NSDraggingInfo,proposedRow row: Int,proposedDropOperation operation: NSTableView.DropOperation) -> NSDragOperation {
        guard canReorder,info.draggingSource as? NSTableView === table,dragOrder == filtered.map(\.name),row>=0,row<=filtered.count,
              info.draggingPasteboard.pasteboardItems?.count == 1,info.draggingPasteboard.string(forType:dragType) != nil else { return [] }
        tableView.setDropRow(row,dropOperation:.above); return .move
    }
    func tableView(_ tableView: NSTableView,acceptDrop info: NSDraggingInfo,row: Int,dropOperation: NSTableView.DropOperation) -> Bool {
        guard info.draggingSource as? NSTableView === table,dragOrder == filtered.map(\.name),
              info.draggingPasteboard.pasteboardItems?.count == 1,let name = info.draggingPasteboard.string(forType:dragType) else { return false }
        return moveLayout(name,to:row)
    }
    func numberOfRows(in tableView: NSTableView) -> Int { filtered.count }
    func tableView(_ tableView: NSTableView,viewFor tableColumn: NSTableColumn?,row: Int) -> NSView? {
        LayoutRowView(recipe:filtered[row],aspectRatio:drawing.aspectRatio,canReorder:canReorder,recorder:layoutRecorder(for:filtered[row].name)) { [self] bundleID in
            if let cached = appIcons[bundleID] { return cached }
            let image = NSWorkspace.shared.urlForApplication(withBundleIdentifier:bundleID).map { NSWorkspace.shared.icon(forFile:$0.path) }
                ?? NSImage(systemSymbolName:"app",accessibilityDescription:"Application")
            appIcons[bundleID] = image
            return image
        }
    }
    func tableViewSelectionDidChange(_ notification: Notification) { drawing.recipe = selected; updateButtons() }
    func controlTextDidChange(_ obj: Notification) { if obj.object as? NSSearchField === search { reload() } }
    // Route before list commands. A pending segment must never restore a
    // layout, invoke Quick Look, or launch the selected application.
    private func handleSectionKey(_ event: NSEvent) -> Bool {
        guard applications != nil, canNavigate, !quickLook.isShown else { return false }
        let flags = event.modifierFlags.intersection([.command,.option,.control,.shift])
        if event.keyCode == 48 && (flags.isEmpty || flags == .shift) {
            if event.isARepeat { return true }
            if resultsHaveFocus {
                return window.makeFirstResponder(segments)
            }
            if focusedSection != nil {
                if flags.isEmpty, section == .layouts, let next = table.nextValidKeyView, next !== segments {
                    window.makeFirstResponder(next)
                } else { focusSearch() }
                return true
            }
        }
        guard let target = focusedSection else { return false }
        switch event.keyCode {
        case 123,124:
            guard flags.isEmpty else { return false }
            let left = event.keyCode == 123
            segments.targetIndex = left == (segments.userInterfaceLayoutDirection == .leftToRight) ? 0 : 1
        case 49,36,76:
            guard flags.isEmpty else { return event.keyCode != 49 }
            if !event.isARepeat { select(target) }
        default: return false
        }
        return true
    }
    func handle(_ event: NSEvent) -> Bool {
        if editingLayout {
            if (window.firstResponder as? NSTextView)?.hasMarkedText() == true { return false }
            guard nameEdit != nil, [36,76,53].contains(event.keyCode) else { return false }
            finishRename(save:event.keyCode != 53)
            window.makeFirstResponder(table)
            return true
        }
        if event.keyCode == 53 {
            if section == .applications { window.close(); return true }
            if quickLook.isShown { quickLook.close(); window.makeFirstResponder(table) } else { cancelAction() }
            return true
        }
        if frozen != nil || task != nil { return false }
        if handleSectionKey(event) { return true }
        if focusedSection != nil { return false }
        if let button = window.firstResponder as? NSButton {
            if [36,76].contains(event.keyCode) && event.modifierFlags.intersection([.command,.option,.control,.shift]).isEmpty {
                if !event.isARepeat { button.performClick(nil) }
                return true
            }
            return false
        }
        if section == .applications { return applications?.handle(event) ?? false }
        if event.keyCode == 49 && event.modifierFlags.intersection([.command,.option,.control,.shift]).isEmpty && canQuickLookFromKeyboard {
            if !event.isARepeat { toggleQuickLook() }; return true
        }
        if event.keyCode == 125 || event.keyCode == 126 {
            let modifiers = event.modifierFlags.intersection([.command,.option,.control,.shift])
            if modifiers == .option { moveSelectedLayout(event.keyCode == 125 ? 1 : -1); return true }
            guard modifiers.isEmpty else { return false }
            if !filtered.isEmpty {
                let next = max(0,min(filtered.count-1,table.selectedRow+(event.keyCode == 125 ? 1 : -1)))
                table.selectRowIndexes(IndexSet(integer:next),byExtendingSelection:false); table.scrollRowToVisible(next); window.makeFirstResponder(table)
            }
            return true
        }
        if event.keyCode == 36 {
            if !event.isARepeat { event.modifierFlags.contains(.command) ? establishLayout() : restoreLayout() }
            return true
        }
        if event.keyCode == 51 && event.modifierFlags.contains(.command) { deleteLayout(); return true }
        return false
    }
    func context() throws -> Context {
        guard let screen = window.screen ?? NSScreen.main else { throw FactoryError("No screen available.") }
        return try Context(screen:screen)
    }
    func run(_ status: String,notify: Bool = false,operation: @escaping @MainActor () async throws -> Void) {
        guard task == nil else { return }
        self.status.stringValue = status
        task = Task { @MainActor [weak self] in
            guard let self else { return }
            defer { task = nil; updateButtons(); if notify { layoutHUD.show(self.status.stringValue) } }
            do { try await Task.sleep(for:.milliseconds(40)); try await operation() }
            catch is CancellationError { self.status.stringValue = "Cancelled. Completed changes are retained." }
            catch { self.status.stringValue = error.localizedDescription }
        }
        updateButtons()
    }
    @objc func startCapture() {
        guard !preview, !editingLayout, task == nil, frozen == nil else { return }
        run("Capturing windows…") { [self] in
            let recipe = try await coordinator.services.capture(context())
            try Task.checkCancellation(); frozen = recipe; name.stringValue = ""
            status.stringValue = "Captured \(recipe.windows.count) windows. Name the frozen layout."
            updateButtons(); window.makeFirstResponder(name)
        }
    }
    @objc func saveCapture() {
        guard !preview, task == nil, var recipe = frozen else { return }
        do {
            recipe.name = try Recipe.normalizedName(name.stringValue)
            if store.catalog.recipes[recipe.name] != nil && !confirm("Replace “\(recipe.name)”?",detail:"The native copy of this layout will be replaced.") { return }
            try store.save(recipe,replace:true); frozen = nil; search.stringValue = ""; reload(select:recipe.name)
            status.stringValue = "Saved \(recipe.name)."; window.makeFirstResponder(search)
        } catch { status.stringValue = error.localizedDescription }
    }
    @objc func restoreLayout() { apply(establish:false) }
    @objc func establishLayout() { apply(establish:true) }
    func apply(establish: Bool) {
        guard !preview, !editingLayout, task == nil, frozen == nil, let recipe = selected else { return }
        do {
            try apply(recipe, establish: establish, on: context())
        } catch {
            status.stringValue = error.localizedDescription
            updateButtons()
        }
    }
    func establishFromShortcut(_ name: String) {
        guard !preview, canNavigate, !shortcutBlocked(), let recipe = store.catalog.recipes[name],
              let screen = NSScreen.main else { return }
        do { try apply(recipe,establish:true,on:Context(screen:screen),notify:true) }
        catch { layoutHUD.show(error.localizedDescription) }
    }
    private func apply(_ recipe: Recipe, establish: Bool, on target: Context, notify: Bool = false) throws {
        try target.check()
        run(establish ? "ESTABLISHING…" : "RESTORING…",notify:notify) { [self] in
            let report = try await coordinator.apply(recipe, establish: establish, context: target) { [weak self] in self?.status.stringValue = $0 }
            lastReceipt = report; status.stringValue = report.summary
        }
    }
    @objc func cancelAction() {
        if let task { task.cancel(); status.stringValue = "Cancelling…" }
        else if frozen != nil { frozen = nil; status.stringValue = "Capture cancelled."; updateButtons(); window.makeFirstResponder(search) }
        else { window.close() }
    }
    @objc func importLayouts() {
        guard !preview, !editingLayout, task == nil, frozen == nil else { return }
        let panel = NSOpenPanel(); panel.allowedContentTypes = [.json]; panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            do { try store.importCatalog(url); reload(); status.stringValue = "Imported a validated copy; the source catalog is unchanged." }
            catch { status.stringValue = error.localizedDescription }
        }
    }
    @objc func exportLayouts() {
        guard !preview, task == nil else { return }
        let panel = NSSavePanel(); panel.allowedContentTypes = [.json]; panel.nameFieldStringValue = "window-factory-layouts.json"
        if panel.runModal() == .OK, let url = panel.url {
            do { try store.catalog.encoded().write(to:url,options:.atomic); status.stringValue = "Catalog exported." }
            catch { status.stringValue = error.localizedDescription }
        }
    }
    @objc func deleteLayout() {
        guard !preview, !editingLayout, task == nil, frozen == nil, let recipe = selected else { return }
        if confirm("Delete “\(recipe.name)”?",detail:"The previous catalog copy is retained for recovery.",actionTitle:"Delete") {
            do { try removeLayout(recipe.name); status.stringValue = "Layout deleted." }
            catch { status.stringValue = error.localizedDescription }
        }
    }
    func confirm(_ message: String,detail: String,actionTitle: String = "Continue") -> Bool {
        let alert = NSAlert(); alert.messageText = message; alert.informativeText = detail
        alert.addButton(withTitle:actionTitle); alert.addButton(withTitle:"Cancel")
        return alert.runModal() == .alertFirstButtonReturn
    }
    @objc func showReport() {
        let alert = NSAlert(); alert.messageText = "Last operation"
        alert.informativeText = lastReceipt?.summary ?? "No operation has run."; alert.runModal()
    }
    @objc func openAccessSettings() {
        NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
    func windowDidResignKey(_ notification: Notification) {
        if ShortcutRecorder.current?.window === window { ShortcutRecorder.current?.cancel() }
        finishRename(save:true)
    }
    func windowWillClose(_ notification: Notification) {
        quickLook.close()
        // Dismissing app search must not cancel an unrelated headless operation.
        if section == .layouts { task?.cancel() }
    }
    func stop() { layoutHUD.stop(); quickLook.close(); task?.cancel(); if let monitor { NSEvent.removeMonitor(monitor) }; monitor = nil }
}
