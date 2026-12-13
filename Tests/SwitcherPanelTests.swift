import AppKit

@main enum SwitcherPanelTests {
    @MainActor static func main() async throws {
        _ = NSApplication.shared
        let picker = WindowSwitcherPanel()
        let origin = SwitcherOrigin(pid:getpid(),windowID:nil,desktops:[])
        let records = (0..<18).map { i in
            let desktop = i/6+1
            return SwitcherWindowRecord(
                window:SwitcherWindowIdentity(id:UInt32(i+1),pid:getpid(),bundleID:"local.test",appName:"Test",element:nil,frame:Frame(x:0,y:0,w:100,h:100)),
                space:UInt64(desktop),display:1,title:"Window \(i+1)",icon:nil,
                location:SwitcherDesktopLocation(display:1,space:UInt64(desktop),displayNumber:1,desktopNumber:desktop,spaceOrder:desktop,isCurrent:desktop == 1,isFullscreen:false))
        }
        picker.render(records,selected:0,origin:origin)
        let panel = NSApplication.shared.windows.first{$0.title == "Window Factory Window Switcher"}!
        let scroll = panel.contentView!.subviews.compactMap{$0 as? NSScrollView}.first!
        let document = scroll.documentView!
        var assertions = 0
        func check(_ value: Bool,_ message: String) {
            assertions += 1
            guard value else { fatalError(message) }
        }
        func row(_ index: Int) -> NSButton { document.subviews.compactMap{$0 as? NSButton}.first{$0.tag == index}! }
        func select(_ index: Int) {
            picker.render(records,selected:index,origin:origin)
            check(scroll.documentView === document,"selection must retain the document")
            check(scroll.contentView.bounds.contains(row(index).frame),"selected row must be fully visible")
        }
        let top = scroll.contentView.bounds.origin
        select(1); select(2); select(3)
        check(scroll.contentView.bounds.origin == top,"visible rows must not move the viewport")
        for index in 4..<18 {
            let before = scroll.contentView.bounds
            let frame = row(index).frame
            select(index)
            let after = scroll.contentView.bounds
            let expected = frame.minY < before.minY ? frame.minY : before.minY
            check(abs(after.minY-expected)<0.01,"down navigation must scroll only to the row edge")
            check(abs(after.minY-before.minY)<=84,"one step must not sweep past multiple rows")
        }
        for index in stride(from:16,through:0,by:-1) {
            let before = scroll.contentView.bounds
            let frame = row(index).frame
            select(index)
            let expected = frame.maxY>before.maxY ? frame.maxY-before.height : before.minY
            check(abs(scroll.contentView.bounds.minY-expected)<0.01,"up navigation must scroll only to the row edge")
        }
        select(17); select(0); select(12); select(6)
        let still = scroll.contentView.bounds
        select(6)
        check(scroll.contentView.bounds == still,"repeated selection must not scroll")
        picker.hide()
        picker.render(Array(records.prefix(2)),selected:0,origin:origin)
        check(scroll.documentView !== document,"new session must rebuild its list")
        check(scroll.documentView!.bounds.height>=scroll.contentSize.height,"short lists must fill the viewport")
        picker.stop()
        for label in ["1","12","123","?","—"] {
            let image = SpaceIndicator.image(label)
            check(image.isTemplate,"indicator adapts to menu-bar appearance")
            check(image.size.height == 18 && image.size.width>=24,"compact outlined badge dimensions")
            let bitmap = NSBitmapImageRep(data:image.tiffRepresentation!)!
            check(bitmap.colorAt(x:0,y:0)!.alphaComponent == 0,"rounded badge corner stays transparent")
        }
        func event(_ id: AEEventID = AEEventID(kAEOpenApplication)) -> NSAppleEventDescriptor {
            NSAppleEventDescriptor(eventClass:AEEventClass(kCoreEventClass),eventID:id,targetDescriptor:nil,returnID:AEReturnID(kAutoGenerateReturnID),transactionID:AETransactionID(kAnyTransactionID))
        }
        check(!LauncherControls.isBackgroundLaunch(nil),"missing launch event is a normal launch")
        check(!LauncherControls.isBackgroundLaunch(event()),"ordinary open shows the library")
        let direct = event(); direct.setParam(NSAppleEventDescriptor(boolean:true),forKeyword:AEKeyword(keyAELaunchedAsLogInItem))
        check(LauncherControls.isBackgroundLaunch(direct),"login marker is recognized")
        let property = event(); property.setParam(NSAppleEventDescriptor(enumCode:OSType(keyAELaunchedAsLogInItem)),forKeyword:AEKeyword(keyAEPropData))
        check(LauncherControls.isBackgroundLaunch(property),"login property-data marker is recognized")
        let unrelated = event(AEEventID(kAEReopenApplication)); unrelated.setParam(NSAppleEventDescriptor(boolean:true),forKeyword:AEKeyword(keyAELaunchedAsLogInItem))
        check(LauncherControls.isBackgroundLaunch(unrelated),"marked login reopen remains quiet")
        check(!FactoryLaunchPolicy.showsLibrary(arguments:[],loginLaunch:LauncherControls.isBackgroundLaunch(property)),"login launches keep the library closed")
        func launchEvent(_ id: AEEventID = AEEventID(kAEOpenApplication)) -> NSAppleEventDescriptor {
            NSAppleEventDescriptor(eventClass:AEEventClass(kCoreEventClass),eventID:id,targetDescriptor:nil,
                returnID:AEReturnID(kAutoGenerateReturnID),transactionID:AETransactionID(kAnyTransactionID))
        }
        check(!LauncherControls.isBackgroundLaunch(nil),"no launch marker preserves deliberate launch")
        check(!LauncherControls.isBackgroundLaunch(launchEvent()),"ordinary application launch shows UI")
        check(!LauncherControls.isBackgroundLaunch(launchEvent(AEEventID(kAEReopenApplication))),"normal Dock reopen is explicit")
        for id in [AEEventID(kAEOpenApplication),AEEventID(kAEReopenApplication)] {
            for marker in [keyAELaunchedAsLogInItem,keyAELaunchedAsServiceItem] {
                let event=launchEvent(id);event.setParam(.null(),forKeyword:AEKeyword(marker))
                check(LauncherControls.isBackgroundLaunch(event),"presence-only login/service marker stays quiet")
                let property=launchEvent(id);property.setParam(NSAppleEventDescriptor(enumCode:OSType(marker)),forKeyword:AEKeyword(keyAEPropData))
                check(LauncherControls.isBackgroundLaunch(property),"property-data login/service marker stays quiet")
            }
            let restored=launchEvent(id);restored.setParam(NSAppleEventDescriptor(enumCode:OSType(kAEYes)),forKeyword:AEKeyword(keyAERestoreAppState))
            check(LauncherControls.isBackgroundLaunch(restored),"session restoration stays quiet on open and reopen")
            let boolean=launchEvent(id);boolean.setParam(NSAppleEventDescriptor(boolean:true),forKeyword:AEKeyword(keyAERestoreAppState))
            check(LauncherControls.isBackgroundLaunch(boolean),"Boolean restoration marker stays quiet")
            let normal=launchEvent(id);normal.setParam(NSAppleEventDescriptor(enumCode:OSType(kAENo)),forKeyword:AEKeyword(keyAERestoreAppState))
            check(!LauncherControls.isBackgroundLaunch(normal),"explicit no-restore marker does not suppress deliberate launch")
        }
        let preferenceName = "WindowFactory.DockTest.\(UUID().uuidString)"
        let dockDefaults = UserDefaults(suiteName:preferenceName)!
        defer { dockDefaults.removePersistentDomain(forName:preferenceName) }
        let dockPreferences = FactoryPreferences(defaults:dockDefaults)
        check(dockPreferences.showDockIcon,"Dock icon starts visible")
        dockPreferences.showDockIcon = false
        check(!FactoryPreferences(defaults:dockDefaults).showDockIcon,"Dock visibility survives preference reload")
        dockPreferences.showDockIcon = true
        check(FactoryPreferences(defaults:dockDefaults).showDockIcon,"Dock visibility restores independently")
        let settingsStore = try LayoutStore(url:URL(fileURLWithPath:NSTemporaryDirectory()).appendingPathComponent("wf-settings-\(UUID().uuidString).json"))
        let uiRegistry = AdapterRegistry(schemaVersion:1,adapters:[])
        let layoutUI = LibraryWindow(store:settingsStore,registry:uiRegistry,preview:false,preferences:dockPreferences)
        check(layoutUI.capture.title == "Capture  ⌘N" && layoutUI.capture.action == #selector(LibraryWindow.startCapture),
              "Capture shows its shortcut and keeps its naming action")
        check(layoutUI.establish.title == "Establish  ⌘↩" && layoutUI.establish.action == #selector(LibraryWindow.establishLayout),
              "Establish keeps its action and Command-Return hint")
        dockPreferences.showShortcutHints = false
        layoutUI.applyPreferences()
        check(layoutUI.capture.title == "Capture", "Capture has no ellipsis with shortcut hints off")
        check(layoutUI.establish.title == "Establish", "Establish uses the same label with shortcut hints off")
        dockPreferences.showShortcutHints = true
        layoutUI.applyPreferences()
        let rowA = Recipe(name:"A",capturedAt:"fixture",windows:[])
        let rowB = Recipe(name:"B",capturedAt:"fixture",windows:[])
        layoutUI.filtered = [rowA,rowB]; layoutUI.table.reloadData()
        layoutUI.table.selectRowIndexes(IndexSet(integer:0),byExtendingSelection:false)
        let rowMenu = layoutUI.contextMenu(for:1)!
        check(layoutUI.selected?.name == "B","context menu selects the clicked row, not the prior selection")
        check(rowMenu.items.filter{!$0.isSeparatorItem}.map(\.title) == ["Restore","Establish","Rename","Assign Shortcut","Delete…"],"layout context menu exposes existing actions")
        check(rowMenu.items.last?.action == #selector(LibraryWindow.deleteLayout) && rowMenu.items.last?.target === layoutUI,"context Delete uses existing confirmation path")
        check(layoutUI.delete.action == #selector(LibraryWindow.deleteLayout) && layoutUI.delete.isEnabled,"visible Delete uses same action without requiring Accessibility")
        check(layoutUI.contextMenu(for:-1) == nil && layoutUI.selected?.name == "B","blank right click cannot target an old selection")
        layoutUI.frozen = rowA; layoutUI.updateButtons()
        check(!layoutUI.delete.isEnabled && layoutUI.contextMenu(for:0) == nil,"capture naming prevents delete and context actions")
        layoutUI.frozen = nil; layoutUI.table.deselectAll(nil); layoutUI.updateButtons()
        check(!layoutUI.delete.isEnabled,"Delete disabled without selection")
        check(settingsStore.catalog.recipes.isEmpty,"menu tests do not mutate catalogs")
        let rowRecipe = Recipe(name:"Two windows",capturedAt:"fixture",windows:[
            Slot(bundleID:"test.app",appName:"Test",ordinal:1,frame:Frame(x:0,y:0,w:0.5,h:1)),
            Slot(bundleID:"test.app",appName:"Test",ordinal:2,frame:Frame(x:0.5,y:0,w:0.5,h:1))])
        var lookups: [String] = []
        let richRow = LayoutRowView(recipe:rowRecipe) { id in lookups.append(id); return nil }
        richRow.frame = NSRect(x:0,y:0,width:320,height:68); richRow.layoutSubtreeIfNeeded()
        check(richRow.apps.count == 1 && richRow.apps[0].count == 2,"one icon per app with an accurate saved-window count")
        check(lookups == ["test.app"],"icons resolve once per distinct app without querying window contents")
        check(richRow.icons.arrangedSubviews.count == 1,"repeated app windows do not duplicate icons")
        check(richRow.nameLabel.stringValue == rowRecipe.name && richRow.textField === richRow.nameLabel,"row retains a native accessible title")
        let rects = richRow.thumbnail.rectangles(in:NSRect(x:0,y:0,width:84,height:52))
        check(rects.count == 2 && abs(rects[0].width-rects[1].width)<0.001 && abs(rects[0].maxX-rects[1].minX)<0.001 && abs(rects[1].minX-42)<0.001,"thumbnail reflects normalized left/right layout geometry")
        check(rects.allSatisfy{NSRect(x:0,y:0,width:84,height:52).contains($0)},"thumbnail stays within its canvas")
        check((richRow.icons.arrangedSubviews[0] as! NSStackView).arrangedSubviews.compactMap{$0 as? NSImageView}.first?.image != nil,"missing apps retain a visible fallback icon")
        let manyRecipe = Recipe(name:"Many apps",capturedAt:"fixture",windows:(0..<8).map { index in
            Slot(bundleID:"test.\(index)",appName:"App \(index)",ordinal:1,frame:Frame(x:0,y:0,w:1,h:1)) })
        let manyRow = LayoutRowView(recipe:manyRecipe) { _ in nil }
        check(manyRow.icons.arrangedSubviews.count == 5 && (manyRow.icons.arrangedSubviews.last as? NSTextField)?.stringValue == "+4","many-app rows cap icons and expose the remainder")
        let rexName = Recipe(name:"Rex",capturedAt:"fixture",windows:rowRecipe.windows)
        let rexNamePart = Recipe(name:"Rex work",capturedAt:"fixture",windows:rowRecipe.windows)
        let containsRex = Recipe(name:"Alpha",capturedAt:"fixture",windows:[Slot(bundleID:"rex",appName:"Rex",ordinal:1,frame:Frame(x:0,y:0,w:1,h:1))])
        check(LibraryPresentation.ordered([containsRex,rexNamePart,rexName],savedOrder:["Alpha","Rex work","Rex"],query:"rex").map(\.name) == ["Rex","Rex work","Alpha"],"exact layout name, partial layout name, then app-only matches")
        check(LibraryPresentation.ordered([containsRex,rexName],savedOrder:["Rex","Rex","gone"],query:"").map(\.name) == ["Rex","Alpha"],"saved order tolerates stale/duplicate names and appends new layouts")
        check(LibraryPresentation.moving(["A","B","C"],name:"A",to:3) == ["B","C","A"],"drop below final row moves down correctly")
        check(LibraryPresentation.moving(["A","B","C"],name:"C",to:0) == ["C","A","B"],"drop above first row moves up correctly")
        check(LibraryPresentation.moving(["A"],name:"gone",to:0) == nil && LibraryPresentation.moving(["A"],name:"A",to:2) == nil,"invalid drops cannot change order")
        let wideCanvas = LibraryPresentation.canvas(in:NSRect(x:0,y:0,width:280,height:400),inset:12,aspect:16.0/9)
        check(abs(wideCanvas.width/wideCanvas.height-16.0/9)<0.001 && wideCanvas.midY == 200,"expanded preview letterboxes to display ratio")
        check(layoutUI.shortcuts.title.isEmpty && layoutUI.shortcuts.imagePosition == .imageOnly,"compact shortcut control has no overlapping title")
        check(!layoutUI.quickLook.isShown && layoutUI.quickLook.contentViewController?.view === layoutUI.drawing,"preview is a closed popover outside the main layout")
        check(layoutUI.quickLook.behavior == .semitransient,"Quick Look uses normal outside-dismissal behavior")
        layoutUI.filtered = [rowA,rowB];layoutUI.table.reloadData()
        check(layoutUI.moveLayout("B",to:0) && dockPreferences.layoutOrder == ["B","A"],"drop order is stored without changing recipes")
        check(FactoryPreferences(defaults:dockDefaults).layoutOrder == ["B","A"],"manual order survives preferences reload")
        layoutUI.search.stringValue = "A"
        check(!layoutUI.moveLayout("B",to:0),"reordering is disabled while search hides rows")
        layoutUI.search.stringValue = "";layoutUI.frozen = rowA
        check(!layoutUI.moveLayout("B",to:0),"reordering is disabled during capture naming")
        layoutUI.frozen = nil
        check(settingsStore.catalog.recipes.isEmpty,"presentation settings never alter layout catalog")
        layoutUI.search.stringValue = "two words"
        check(!layoutUI.canQuickLookFromKeyboard,"Space remains text input while editing a nonempty search")
        layoutUI.search.stringValue = ""

        let keyboardRecipes = ["A","B","C"].map { Recipe(name:$0,capturedAt:"fixture",windows:rowRecipe.windows) }
        settingsStore.catalog.recipes = Dictionary(uniqueKeysWithValues:keyboardRecipes.map{($0.name,$0)})
        let catalogBeforeOrdering = try settingsStore.catalog.encoded()
        dockPreferences.layoutOrder = ["A","B","C"];layoutUI.reload(select:"B")
        func arrow(_ code: UInt16,_ flags: NSEvent.ModifierFlags) -> NSEvent {
            NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:flags,timestamp:0,windowNumber:0,context:nil,characters:"",charactersIgnoringModifiers:"",isARepeat:false,keyCode:code)!
        }
        check(layoutUI.handle(arrow(126,.option)) && layoutUI.filtered.map(\.name) == ["B","A","C"] && layoutUI.selected?.name == "B","Option Up moves and retains the selected layout")
        check(!layoutUI.moveSelectedLayout(-1),"moving above the first row is a no-op")
        check(layoutUI.handle(arrow(125,.option)) && layoutUI.filtered.map(\.name) == ["A","B","C"] && layoutUI.selected?.name == "B","Option Down moves down one row and keeps selection")
        let orderBeforeSelection = dockPreferences.layoutOrder
        check(layoutUI.handle(arrow(125,[])) && layoutUI.selected?.name == "C" && dockPreferences.layoutOrder == orderBeforeSelection,"plain arrows select without changing order")
        check(!layoutUI.moveSelectedLayout(1),"moving below the last row is a no-op")
        check(!layoutUI.handle(arrow(126,[.option,.command])) && layoutUI.selected?.name == "C","other modified arrow commands are not intercepted")
        layoutUI.search.stringValue = "A";layoutUI.reload()
        check(!layoutUI.moveSelectedLayout(1) && dockPreferences.layoutOrder == orderBeforeSelection,"keyboard ordering is disabled while filtering")
        layoutUI.search.stringValue = "";layoutUI.reload(select:"B");layoutUI.frozen = rowA
        check(!layoutUI.canQuickLookFromKeyboard,"capture naming cannot open Quick Look")
        check(!layoutUI.moveSelectedLayout(-1),"keyboard ordering is disabled during capture naming")
        layoutUI.frozen = nil;layoutUI.table.deselectAll(nil)
        check(!layoutUI.moveSelectedLayout(-1),"no selection cannot reorder")
        check(try settingsStore.catalog.encoded() == catalogBeforeOrdering,"keyboard ordering does not change recipe bytes")
        check(FactoryPreferences(defaults:dockDefaults).layoutOrder == orderBeforeSelection,"keyboard ordering uses the same persisted order as dragging")
        let settings = SettingsWindow(store:settingsStore,preferences:FactoryPreferences())
        settings.refresh(); settings.window.contentView!.layoutSubtreeIfNeeded()
        let nav = settings.navigation
        check(nav.panes == [.general,.shortcuts,.applications,.layouts,.about], "preview omits unavailable tiling controls")
        check(nav.current == .general && nav.sidebar.selectedRow == 0, "General selected on first open")
        check(settings.window.frame.height<=(NSScreen.main?.visibleFrame.height ?? 2000),"Settings fits usable display height")
        try ShortcutValidation.validate([:])
        let definitions = ShortcutDefinition.all
        check(definitions.count == 31 && Set(definitions.map(\.id)).count == 31,"all 31 commands have stable distinct IDs")
        for (index,geometry) in GeometryShortcut.all.enumerated() {
            check(definitions[index].standard.key == geometry.keyCode && definitions[index].standard.modifiers == geometry.modifiers,"geometry defaults match working controls")
        }
        let referenceShortcut = definitions.first{$0.id == "library.1"}!
        check(referenceShortcut.standard.key == 44 && referenceShortcut.standard.modifiers == ShortcutChord.hyper,"Keyboard Shortcuts defaults to Hyper slash")
        check(referenceShortcut.standard.actionHint == "Tab + /","reference button uses the same global chord")
        let alternateHint = ShortcutChord(key:79,modifiers:ShortcutChord.hyper,name:"F18")
        check(alternateHint.actionHint == "Tab + F18","a custom global reference binding produces a current hint")
        try checkLayoutEditing(recipes:keyboardRecipes,registry:uiRegistry,defaults:dockDefaults,check:check)
        let statusMenu = SpaceIndicator.menu(target:nil)
        check(statusMenu.items.dropFirst().map { $0.isSeparatorItem ? "|" : $0.title } ==
              ["|","Open Window Factory","Tiling…","|","New Codex Window","System Commands","|",
               "Settings…","Keyboard Shortcuts…","Improve this app…","|","Quit Window Factory"],
              "menu groups navigation, actions, preferences and quit")
        check(statusMenu.items.last?.title == "Quit Window Factory" && statusMenu.items.last?.keyEquivalent == "q","badge menu offers Quit")
        check(statusMenu.items.last?.keyEquivalentModifierMask == .command,"badge Quit uses standard Command Q")
        SpaceIndicator.updateShortcuts(in:statusMenu,preferences:dockPreferences)
        let menuLibrary = statusMenu.items.first{$0.identifier?.rawValue == "library.0"}!
        let menuReference = statusMenu.items.first{$0.identifier?.rawValue == "library.1"}!
        check(menuLibrary.keyEquivalent == "r" && menuLibrary.keyEquivalentModifierMask == [.control,.option,.command],"badge library hint uses saved default chord")
        check(menuReference.keyEquivalent == "/" && statusMenu.items.first{$0.identifier?.rawValue == "settings"}?.keyEquivalent == ",","reference and Settings show their commands")
        let customMenuChord = ShortcutChord(key:79,modifiers:ShortcutChord.hyper,name:"F18")
        try dockPreferences.shortcuts.save(["library.0":customMenuChord])
        SpaceIndicator.updateShortcuts(in:statusMenu,preferences:dockPreferences)
        check(menuLibrary.keyEquivalent == String(UnicodeScalar(0xF715)!) && menuLibrary.toolTip == "Tab + F18","badge hint refreshes from a changed stored binding")
        try dockPreferences.shortcuts.save([:])
        SpaceIndicator.updateShortcuts(in:statusMenu,preferences:dockPreferences)
        check(menuLibrary.keyEquivalent == "r","reset restores the menu hint")
        check(ShortcutChord(key:123,modifiers:ShortcutChord.hyper,name:"←").menuKeyEquivalent == String(UnicodeScalar(0xF702)!),"special-key menu hints use native key equivalents")
        check(!richRow.dragGrip.isHidden && richRow.dragGrip.image != nil,"full rows expose a drag grip")
        let filteredRow = LayoutRowView(recipe:rowRecipe,canReorder:false) { _ in nil }
        check(filteredRow.dragGrip.isHidden,"filtered/busy rows do not advertise unavailable dragging")
        let library = definitions.first{$0.group == .library}!
        let custom = ShortcutChord(key:79,modifiers:ShortcutChord.hyper,name:"F18")
        let shortcutStore = KeybindingStore(defaults:dockDefaults)
        try shortcutStore.save([library.id:custom])
        check(KeybindingStore(defaults:dockDefaults).chord(library) == custom,"custom binding survives reload")
        check(shortcutStore.chord(library).label == "⌃⌥⌘ F18","display uses current binding")
        func rejects(_ draft: [String:ShortcutChord]) -> Bool { do { try ShortcutValidation.validate(draft); return false } catch { return true } }
        check(rejects([library.id:definitions[0].standard]),"duplicate default binding rejected")
        check(rejects([library.id:ShortcutChord(key:15,modifiers:ShortcutChord.hyper|ShortcutChord.shift,name:"R")]),"Hammerspoon fallback reserved")
        check(rejects([library.id:ShortcutChord(key:124,modifiers:ShortcutChord.control,name:"→")]),"macOS desktop navigation reserved")
        check(rejects(["unknown":custom]),"unknown command rejected")
        for (key,name) in ShortcutChord.functionKeys {
            for modifiers in [UInt32(0),ShortcutChord.shift] {
                let function = ShortcutChord(key:key,modifiers:modifiers,name:name)
                try shortcutStore.save([library.id:function])
                check(KeybindingStore(defaults:dockDefaults).chord(library) == function,"function-key modifier variants survive reload")
            }
        }
        for key in [UInt32(0),18,36,48,49,51,53,76,115,123] {
            for modifiers in [UInt32(0),ShortcutChord.shift] {
                check(rejects([library.id:ShortcutChord(key:key,modifiers:modifiers,name:"F13")]),"ordinary key cannot bypass modifier protection with a function-key label")
            }
        }
        let bareF13 = ShortcutChord(key:105,modifiers:0,name:"F13")
        let shiftedF13 = ShortcutChord(key:105,modifiers:ShortcutChord.shift,name:"F13")
        check(bareF13.label == "F13" && shiftedF13.label == "⇧ F13","function-key captions have no stray leading space")
        try ShortcutValidation.validate([library.id:bareF13],additional:[ShortcutAssignment(title:"New window",chord:shiftedF13)])
        do {
            try ShortcutValidation.validate([library.id:bareF13],additional:[ShortcutAssignment(title:"App launch",chord:bareF13)])
            check(false,"function-key collision must fail")
        } catch { check(true,"function-key collisions share existing validation") }

        try shortcutStore.save([:])
        check(KeybindingStore(defaults:dockDefaults).chord(library) == library.standard,"reset restores defaults")
        dockDefaults.set(Data("invalid".utf8),forKey:"shortcutOverrides.v1")
        let damaged = KeybindingStore(defaults:dockDefaults)
        check(damaged.loadError != nil && damaged.chord(library) == library.standard,"invalid saved data safely uses defaults")
        func allViews(_ root: NSView) -> [NSView] { [root]+root.subviews.flatMap{allViews($0)} }
        let general = nav.page(.general)!
        let labels = allViews(general).compactMap { ($0 as? NSTextField)?.stringValue }
        check(["Startup","Appearance","Access"].allSatisfy(labels.contains), "General groups related controls")
        check(allViews(general).compactMap { $0 as? NSSwitch }.count == 6, "all six General switches remain available")
        let access = allViews(general).compactMap { $0 as? NSButton }.first { $0.toolTip == "Accessibility Settings…" }
        check(access?.action != nil && access?.image != nil, "General permission status opens Accessibility Settings")
        let tiling = TilingSettings(options: TilingOptions(defaults: dockDefaults))
        settings.addTiling(tiling.view)
        check(nav.panes == [.general,.shortcuts,.applications,.layouts,.tiling,.about], "About remains last after Tiling is attached")
        check(nav.panes.allSatisfy { $0.image != nil } && nav.panes[4].image?.isTemplate == true, "every pane has a symbol, Tiling uses a template")
        let panes = PaneMark.panes(in: NSRect(x:0,y:0,width:4,height:4))
        check(panes.count == 6 && panes.map { $0.width * $0.height } == [2,1,1,4,4,4], "Tiling and app artwork retain the six-pane arrangement")
        var opens = 0
        settings.onShortcuts = { opens += 1 }
        let minimum = settings.window.contentMinSize
        settings.window.setContentSize(minimum)
        func sidebarArrow(down: Bool) {
            let text = String(UnicodeScalar(down ? NSDownArrowFunctionKey : NSUpArrowFunctionKey)!)
            let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [.numericPad, .function],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: settings.window.windowNumber,
                context: nil, characters: text, charactersIgnoringModifiers: text,
                isARepeat: false, keyCode: down ? 125 : 126)!
            nav.sidebar.keyDown(with: event)
        }
        for pane in nav.panes {
            settings.window.contentView!.layoutSubtreeIfNeeded()
            check(settings.window.contentView!.bounds.size == minimum, "pane changes preserve the minimum window size")
            check(nav.current == pane && nav.heading.stringValue == pane.rawValue, "native down arrow selects "+pane.rawValue)
            check(nav.page(pane)?.window === settings.window && nav.reference.window === settings.window, "active pane and persistent reference attached")
            check(nav.panes.filter { nav.page($0)?.window != nil } == [pane], "inactive panes removed from focus loop")
            if pane != .about { sidebarArrow(down: true) }
        }
        nav.reference.performClick(nil)
        check(opens == 1, "persistent toolbar action opens shortcut reference from About")
        sidebarArrow(down: false)
        check(nav.current == .tiling && tiling.session.window === settings.window, "Up returns to the connected tiling controls")
        nav.sidebar.selectRowIndexes(IndexSet(integer:0),byExtendingSelection:false)
        settings.window.contentView!.layoutSubtreeIfNeeded()
        check(access.map { general.bounds.contains(general.convert($0.bounds, from: $0)) } == true, "Access fits minimum Settings size")
        check(!settings.window.isVisible, "navigating the fixture never opens Settings")
        let reference = ShortcutReferenceWindow(preferences:dockPreferences)
        reference.refresh(); reference.window.contentView!.layoutSubtreeIfNeeded()
        let referenceText = allViews(reference.window.contentView!).compactMap{$0 as? NSTextView}.first!
        let layout = referenceText.layoutManager!,container = referenceText.textContainer!
        layout.ensureLayout(for:container)
        func commandX(_ title: String) -> CGFloat {
            let character = (referenceText.string as NSString).range(of:title).location
            let glyph = layout.glyphIndexForCharacter(at:character)
            return layout.lineFragmentRect(forGlyphAt:glyph,effectiveRange:nil).minX+layout.location(forGlyphAt:glyph).x
        }
        check(abs(commandX("Next size")-commandX("Previous size"))<0.1,"Shift modifiers must not shift the action column")
        check(abs(commandX("Next size")-commandX("Focus left"))<0.1,"action column aligns across shortcut groups")
        func glyphX(_ character: Int) -> CGFloat {
            let glyph = layout.glyphIndexForCharacter(at:character)
            return layout.lineFragmentRect(forGlyphAt:glyph,effectiveRange:nil).minX+layout.location(forGlyphAt:glyph).x
        }
        func mainKeyX(_ action: String) -> CGFloat {
            let source = referenceText.string as NSString
            let line = source.lineRange(for:source.range(of:action))
            let row = source.substring(with:line)
            let parts = row.components(separatedBy:"\t")
            return glyphX(line.location+(parts[0]+"\t"+parts[1]+"\t").utf16.count)
        }
        check(abs(mainKeyX("Next size")-mainKeyX("Previous size"))<0.1,"Shift must not shift the main-key column")
        check(abs(mainKeyX("Next size")-mainKeyX("Focus left"))<0.1,"main keys align across groups")
        check(abs(mainKeyX("Next size")-mainKeyX("Select window"))<0.1,"unmodified navigation keys use the same key column")
        check(abs(commandX("Next size")-commandX("Select window"))<0.1,"long navigation names must not push the action to another tab stop")
        let nextSize = ShortcutDefinition.all.first{$0.title == "Next size"}!
        try dockPreferences.shortcuts.save([nextSize.id:ShortcutChord(key:121,modifiers:ShortcutChord.hyper,name:"Page Down")])
        reference.refresh(); layout.ensureLayout(for:container)
        check(abs(mainKeyX("Next size")-mainKeyX("Previous size"))<0.1,"custom key names retain their column")
        check(abs(commandX("Next size")-commandX("Previous size"))<0.1,"custom key names retain the action column")
        let recorder = ShortcutRecorder(nextSize,manager:nil)
        check(recorder.alignment == .right,"Settings shortcut buttons align to the right")
        let attributes = recorder.attributedTitle
        check((attributes.attribute(.paragraphStyle,at:0,effectiveRange:nil) as? NSParagraphStyle)?.alignment == .right,"attributed button text preserves right alignment")
        check((attributes.attribute(.kern,at:0,effectiveRange:nil) as? NSNumber)?.doubleValue == ShortcutChord.modifierTracking,"Settings modifier symbols receive subtle tracking")
        check(attributes.attribute(.kern,at:nextSize.standard.modifierLabel.utf16.count-1,effectiveRange:nil) == nil,"no tracking trails the last modifier")
        check(recorder.title == nextSize.standard.label,"visual formatting preserves shortcut text")
        let appSuite = "WindowFactory.AppLaunchTest.\(UUID().uuidString)"
        let appDefaults = UserDefaults(suiteName:appSuite)!
        defer { appDefaults.removePersistentDomain(forName:appSuite) }
        let appRoot = URL(fileURLWithPath:NSTemporaryDirectory()).appendingPathComponent("wf-app-fixture-\(UUID().uuidString)")
        let appURL = appRoot.appendingPathComponent("Fixture.app")
        try FileManager.default.createDirectory(at:appURL.appendingPathComponent("Contents"),withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:appRoot) }
        let appInfo = ["CFBundleDisplayName":"","CFBundleIdentifier":"local.fixture.launch","CFBundleName":"Fixture App","CFBundleVersion":"1","CFBundlePackageType":"APPL"]
        try PropertyListSerialization.data(fromPropertyList:appInfo,format:.xml,options:0).write(to:appURL.appendingPathComponent("Contents/Info.plist"))
        let named = try ApplicationLauncher.readApplication(appURL, slot: 1)
        check(named.name == "Fixture App", "empty display name falls back to the bundle name")
        let fileNamedURL = appRoot.appendingPathComponent("Filename Fallback.app")
        let contents = fileNamedURL.appendingPathComponent("Contents")
        try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
        let blankInfo = ["CFBundleIdentifier":"local.fixture.filename","CFBundleName":"  ","CFBundleDisplayName":"\u{200B}"]
        try PropertyListSerialization.data(fromPropertyList:blankInfo, format:.xml, options:0).write(to:contents.appendingPathComponent("Info.plist"))
        check(try ApplicationLauncher.readApplication(fileNamedURL, slot: 2).name == "Filename Fallback", "invisible bundle names fall back to the filename")
        let appKeys = KeybindingStore(defaults:appDefaults)
        let apps = ApplicationLauncher(defaults:appDefaults,shortcuts:appKeys,live:false)
        let host = LibraryWindow(store:settingsStore,registry:uiRegistry,preview:false,preferences:dockPreferences,launcher:apps)
        defer { host.stop() }
        let applicationUI = host.applications!
        host.window.setFrame(NSRect(origin:.zero,size:host.window.minSize),display:false)
        host.window.contentView?.layoutSubtreeIfNeeded()
        let actions = [host.capture,host.restore,host.establish]
        check(actions.allSatisfy { $0.frame.width >= $0.intrinsicContentSize.width - 1 } &&
            host.establish.frame.maxX <= host.establish.superview!.bounds.maxX + 1, "all footer actions fit at minimum width")
        let originalFrame = host.window.frame
        host.search.stringValue = "B"; host.reload()
        host.segments.selectedSegment = 0; host.changeSection()
        check(host.section == .applications && applicationUI.view.window === host.window && host.search.isHiddenOrHasHiddenAncestor, "one window presents only Applications")
        check(host.capture.superview === host.restore.superview && host.restore.superview === host.establish.superview, "layout actions share the footer")
        applicationUI.search.stringValue = "no such result"
        applicationUI.reload()
        check(host.handle(arrow(36,[])) && host.section == .applications && host.task == nil, "empty results cannot restore a hidden layout")
        applicationUI.search.stringValue = "est"
        applicationUI.reload()
        check(applicationUI.layoutCommandSelected && host.handle(arrow(36,[])), "Return chooses Establish Layout")
        check(host.section == .layouts && host.segments.selectedSegment == 1 && host.window.frame == originalFrame, "handoff uses the same window and frame")
        check(host.search.stringValue == "B" && host.selected?.name == "B" && applicationUI.view.isHidden, "layout selection and filter survive")
        let repeatedReturn = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
            windowNumber: host.window.windowNumber, context: nil, characters: "\r", charactersIgnoringModifiers: "\r",
            isARepeat: true, keyCode: 36)!
        check(host.handle(repeatedReturn) && host.task == nil, "held Return cannot restore a layout after handoff")
        host.search.stringValue = ""; host.reload(select:"B")
        for code: UInt16 in [49,36,76] {
            host.window.makeFirstResponder(host.table)
            check(host.handle(arrow(48,[])) && host.focusedSection == .applications, "Tab targets Applications from layout results")
            check(!host.canQuickLookFromKeyboard && host.section == .layouts, "focus alone never switches or previews")
            check(host.handle(repeatedReturn) && host.section == .layouts && host.task == nil, "held Return cannot confirm or restore")
            check(host.handle(arrow(36,.command)) && host.task == nil, "pending section cannot establish a layout")
            check(host.handle(arrow(code,[])) && host.section == .applications && host.task == nil, "confirm section without running layout actions")
            host.window.makeFirstResponder(applicationUI.table)
            check(host.handle(arrow(48,[])) && host.focusedSection == .layouts, "Tab targets Layouts from applications")
            check(host.handle(arrow(123,[])) && host.focusedSection == .applications, "left arrow points to Applications")
            check(host.handle(arrow(124,[])) && host.focusedSection == .layouts, "right arrow points to Layouts")
            check(host.handle(arrow(code,[])) && host.section == .layouts && host.selected?.name == "B", "return to the same layout")
        }
        host.window.makeFirstResponder(host.table)
        check(host.canQuickLookFromKeyboard && !host.handle(arrow(48,.control)), "preserve Quick Look and modified Tab")
        host.frozen = rowA; host.updateButtons()
        check(!host.handle(arrow(48,[])), "capture naming keeps normal Tab navigation")
        host.segments.selectedSegment = 0; host.changeSection()
        check(!host.segments.isEnabled && host.segments.selectedSegment == 1 && host.section == .layouts, "capture naming guards the active view")
        host.cancelAction()
        check(host.select(.applications) && applicationUI.search.stringValue.isEmpty, "returning starts a fresh app search")
        host.task = Task { }
        host.updateButtons()
        check(!host.select(.layouts) && !host.segments.isEnabled, "active agent task blocks switching")
        host.windowWillClose(Notification(name:NSWindow.willCloseNotification))
        check(host.task?.isCancelled == false, "closing app search leaves agent work alone")
        host.task = nil; host.updateButtons()
        let improvementUI = ImprovementsWindow(store:ImprovementStore(url:appRoot.appendingPathComponent("improvements.json"),version:"test",build:"64"),preferences:dockPreferences)
        for floating in [false,true,false] {
            dockPreferences.keepLibraryOnTop = floating
            layoutUI.applyPreferences(); host.applyPreferences(); improvementUI.applyPreferences()
            let expected: NSWindow.Level = floating ? .floating : .normal
            check(layoutUI.window.level == expected,"picker follows keep-on-top preference")
            check(applicationUI.view.window?.level == expected,"Applications shares the main window level")
            check(improvementUI.window.level == layoutUI.window.level,"Improve Window Factory can order in front of the picker at either level")
        }
        check(apps.entries.count == 1 && apps.entries[0].isSearch && !apps.entries[0].enabled,"new Applications search command starts unassigned and disabled")
        let fixtureID = try apps.add(appURL)
        host.select(.layouts); host.select(.applications)
        check(applicationUI.selectedApp?.bundleID == "local.fixture.launch", "blank app search starts on a real app")
        check(host.handle(arrow(126,[])) && applicationUI.layoutCommandSelected && host.selected?.name == "B", "app arrows do not move layout selection")
        check(try apps.add(appURL) == fixtureID && apps.entries.count == 2,"app picker identity deduplicates by bundle ID")
        let rexChord = ShortcutChord(key:17,modifiers:ShortcutChord.hyper,name:"T")
        try apps.setShortcut(rexChord,id:fixtureID)
        check(!apps.entries.first{$0.id==fixtureID}!.enabled,"recording does not silently claim a shortcut")
        try apps.setEnabled(true,id:fixtureID)
        let savedApps = appDefaults.data(forKey:"applicationLaunchers.v1")!
        check(ApplicationLauncher(defaults:appDefaults,shortcuts:appKeys,live:false).entries == apps.entries,"selected app and chord/enabled state persist together")
        do {try apps.setShortcut(ShortcutChord(key:1,modifiers:ShortcutChord.hyper,name:"S"),id:fixtureID);check(false,"stash clash must fail")} catch {check(true,"app shortcuts reject existing window-command clashes")}
        check(appDefaults.data(forKey:"applicationLaunchers.v1") == savedApps && apps.entries.first{$0.id==fixtureID}!.shortcut == rexChord,"rejected app binding preserves old configuration")
        let fixedManager = KeybindingManager(store:appKeys);fixedManager.additionalShortcuts = {apps.reservedShortcuts}
        do {try fixedManager.set(rexChord,for:nextSize);check(false,"fixed command must reject app clash")}catch{check(true,"window-command editor rejects app-binding collisions before OS changes")}
        let commandSpace = ShortcutChord(key:49,modifiers:ShortcutChord.command,name:"Space")
        let searchID = apps.entries.first(where: \.isSearch)!.id
        do {try apps.setShortcut(commandSpace,id:fixtureID);check(false,"ordinary launch must reject Command-Space")} catch {check(true,"Command-Space is specific to Applications Search")}
        try apps.setShortcut(commandSpace,id:searchID)
        try apps.setEnabled(true,id:searchID)
        let reloadedApps = ApplicationLauncher(defaults:appDefaults,shortcuts:appKeys,live:false)
        check(reloadedApps.entries.first(where: \.isSearch)?.shortcut == commandSpace && reloadedApps.loadError == nil,"search Command-Space survives reload")
        try ShortcutValidation.validate(appKeys.overrides,additional:apps.reservedShortcuts)
        for reserved in [ShortcutChord(key:48,modifiers:ShortcutChord.command,name:"Tab"),
                         ShortcutChord(key:49,modifiers:ShortcutChord.command|ShortcutChord.shift,name:"Space")] {
            do {try apps.setShortcut(reserved,id:searchID);check(false,"reserved chord must fail")} catch {check(true,"other reserved chords still fail for search")}
        }
        try apps.configureSearchShortcut(ShortcutChord(key:0,modifiers:ShortcutChord.hyper,name:"A"),enabled:false)
        do {try apps.setShortcut(ShortcutChord(key:0,modifiers:ShortcutChord.hyper,name:"A"),id:fixtureID);check(false,"search shortcut clash must fail")}catch{check(true,"search and app chords share collision validation")}
        reference.applications = apps;reference.refresh()
        check(referenceText.string.contains("APPLICATIONS") && referenceText.string.contains("Open / hide Fixture App"),"shortcut reference reads current application records")
        try apps.setEnabled(false,id:fixtureID);try apps.setShortcut(nil,id:fixtureID)
        check(apps.entries.first{$0.id==fixtureID}!.shortcut == nil,"clearing a shortcut retains the app entry")
        let alternateURL = appRoot.appendingPathComponent("Moved Fixture.app")
        try FileManager.default.copyItem(at:appURL,to:alternateURL)
        check(try apps.add(alternateURL) == fixtureID && apps.entries.first{$0.id==fixtureID}!.path == alternateURL.path,"reselecting a relocated app refreshes its path without losing identity")
        try apps.remove(fixtureID)
        check(apps.entries.count == 1 && apps.entries[0].isSearch,"removing an app does not remove Applications search")
        check(try settingsStore.catalog.encoded() == catalogBeforeOrdering,"application configuration never changes saved layout recipes")
        var previouslyBlank = named
        previouslyBlank.name = "  "
        previouslyBlank.enabled = true
        previouslyBlank.shortcut = rexChord
        appDefaults.set(try JSONEncoder().encode(ApplicationEnvelope(version:1, entries:[previouslyBlank])), forKey:"applicationLaunchers.v1")
        previouslyBlank.name = "Fixture App"
        let recovered = ApplicationLauncher(defaults:appDefaults,shortcuts:appKeys,live:false)
        check(recovered.entries.contains(previouslyBlank), "saved invisible name recovers without losing identity or binding")
        appDefaults.set(Data("invalid".utf8),forKey:"applicationLaunchers.v1")
        let invalidApps = ApplicationLauncher(defaults:appDefaults,shortcuts:appKeys,live:false)
        check(invalidApps.loadError != nil,"invalid app configuration is explicit")
        do {_ = try invalidApps.add(appURL);check(false,"invalid saved state must not be overwritten")}catch{check(appDefaults.data(forKey:"applicationLaunchers.v1") == Data("invalid".utf8),"corrupt app settings are preserved for recovery")}
        let sortEntries = [
            ApplicationEntry(id:UUID(),slot:1,bundleID:"local.fixture.zeta",name:"Zeta",path:appURL.path,enabled:false),
            ApplicationEntry(id:UUID(),slot:2,bundleID:"local.fixture.beta",name:"beta",path:appURL.path,shortcut:shiftedF13,enabled:false),
            ApplicationEntry(id:UUID(),slot:3,bundleID:"local.fixture.alpha",name:"Alpha",path:appURL.path,shortcut:bareF13,enabled:true)
        ]
        check(ApplicationListOrder.sorted(sortEntries).map(\.name) == ["Alpha","beta","Zeta"],"app names sort alphabetically")
        check(ApplicationListOrder.sorted(sortEntries,column:"app",ascending:false).map(\.name) == ["Zeta","beta","Alpha"],"name sort reverses")
        check(ApplicationListOrder.sorted(sortEntries,column:"enabled",ascending:false).map(\.name) == ["Alpha","beta","Zeta"],"enabled-first groups retain alphabetic ties")
        check(ApplicationListOrder.sorted(sortEntries,column:"enabled",ascending:true).map(\.name) == ["beta","Zeta","Alpha"],"disabled-first reverses the state groups")
        check(ApplicationListOrder.sorted(sortEntries,column:"key",ascending:false).map(\.name) == ["Alpha","beta","Zeta"],"assigned-first groups retain alphabetic ties")
        check(ApplicationListOrder.sorted(sortEntries,column:"key",ascending:true).map(\.name) == ["Zeta","Alpha","beta"],"unassigned-first sorting")
        let sortSuite = "WindowFactory.AppSortTest.\(UUID().uuidString)"
        // Use an isolated domain; never read or write the production app catalog.
        let isolatedSortDefaults = UserDefaults(suiteName:sortSuite)!
        defer { isolatedSortDefaults.removePersistentDomain(forName:sortSuite) }
        let sortData = try JSONEncoder().encode(ApplicationEnvelope(version:1,entries:sortEntries))
        isolatedSortDefaults.set(sortData,forKey:"applicationLaunchers.v1")
        let sortKeys = KeybindingStore(defaults:isolatedSortDefaults)
        let sortLauncher = ApplicationLauncher(defaults:isolatedSortDefaults,shortcuts:sortKeys,live:false)
        let editor = ApplicationsEditor();editor.connect(sortLauncher)
        check(editor.displayedEntries.filter{!$0.isSearch}.map(\.name) == ["Alpha","beta","Zeta"],"editor defaults to name order")
        let alphaID = sortEntries[2].id,betaID = sortEntries[1].id
        editor.table.selectRowIndexes(IndexSet(integer:editor.displayedEntries.firstIndex{$0.id==alphaID}!),byExtendingSelection:false)
        editor.table.sortDescriptors = [NSSortDescriptor(key:"enabled",ascending:true)];editor.refresh()
        check(editor.displayedEntries[editor.table.selectedRow].id == alphaID,"sorting preserves selected app identity")
        check(isolatedSortDefaults.data(forKey:"applicationLaunchers.v1") == sortData,"sorting never writes the binding catalog")
        let betaRow = editor.displayedEntries.firstIndex{$0.id==betaID}!
        let enabledColumn = editor.table.tableColumns.first{$0.identifier.rawValue == "enabled"}!
        let enabledSwitch = editor.tableView(editor.table,viewFor:enabledColumn,row:betaRow) as! NSSwitch
        enabledSwitch.state = .on
        _ = NSApp.sendAction(enabledSwitch.action!,to:enabledSwitch.target,from:enabledSwitch)
        check(sortLauncher.entries.first{$0.id==betaID}!.enabled && sortLauncher.entries.first{$0.id==alphaID}!.enabled,"sorted-row toggle edits the intended UUID")
        reference.applications=sortLauncher;reference.refresh()
        let alphaRange=(referenceText.string as NSString).range(of:"Open / hide Alpha"),betaRange=(referenceText.string as NSString).range(of:"Open / hide beta")
        check(alphaRange.location != NSNotFound && alphaRange.location<betaRange.location,"shortcut reference alphabetizes app commands")
        editor.table.selectRowIndexes(IndexSet(integer:editor.displayedEntries.firstIndex{$0.id==alphaID}!),byExtendingSelection:false)
        _ = NSApp.sendAction(NSSelectorFromString("clearShortcut"),to:editor,from:nil)
        check(sortLauncher.entries.first{$0.id==alphaID}!.shortcut == nil && sortLauncher.entries.first{$0.id==betaID}!.shortcut == shiftedF13,"clear shortcut follows selected UUID after sort/reload")
        // Regression: running apps must receive the same Launch Services open
        // request as cold apps, including app-owned reopen handling.
        let currentProcess = NSRunningApplication.current
        for processCount in [0,1] {
            var requests = 0
            let opening = ApplicationOpening(running:{ _ in Array(repeating:currentProcess,count:processCount) },request:{ url,configuration in
                requests += 1
                check(url == appURL,"opening preserves the selected application URL")
                check(configuration.activates && !configuration.createsNewApplicationInstance && !configuration.hides,"open requests activation without extra process or hiding")
                await Task.yield()
                return currentProcess
            })
            let opened = try await opening.open(ApplicationEntry(id:UUID(),slot:1,bundleID:"local.fixture.launch",name:"Fixture App",path:appURL.path,enabled:false),url:appURL)
            check(requests == 1 && opened.processIdentifier == currentProcess.processIdentifier,"cold/running apps both dispatch exactly one workspace request")
        }
        var ambiguousRequests = 0
        let ambiguousOpening = ApplicationOpening(running:{ _ in [currentProcess,currentProcess] },request:{ _,_ in ambiguousRequests += 1;return currentProcess })
        let openingEntry = ApplicationEntry(id:UUID(),slot:1,bundleID:"local.fixture.launch",name:"Fixture App",path:appURL.path,enabled:false)
        do { _ = try await ambiguousOpening.open(openingEntry,url:appURL);check(false,"ambiguous app copies must be rejected") }
        catch { check(ambiguousRequests == 0,"ambiguous copies never dispatch an open") }
        var failedRequests = 0
        let failedOpening = ApplicationOpening(running:{ _ in [currentProcess] },request:{ _,_ in failedRequests += 1;throw FactoryError("Fixture open failed") })
        do { _ = try await failedOpening.open(openingEntry,url:appURL);check(false,"workspace failure must propagate") }
        catch { check(failedRequests == 1 && error.localizedDescription == "Fixture open failed","workspace errors propagate without duplicate retries") }
        for (processCount,frontmost) in [(0,Int32(-1)),(1,Int32(-1)),(1,currentProcess.processIdentifier)] {
            var opens = 0,hides = 0
            let toggling = ApplicationOpening(running:{ _ in Array(repeating:currentProcess,count:processCount) },request:{ _,_ in opens += 1;return currentProcess },frontmostPID:{frontmost},hide:{ app in
                check(app.processIdentifier == currentProcess.processIdentifier,"hide targets the selected app process")
                hides += 1;return true
            },hidden:{_ in hides>0})
            let hidden = try await toggling.toggle(openingEntry,url:appURL)
            let shouldHide = processCount == 1 && frontmost == currentProcess.processIdentifier
            check(hidden == shouldHide && hides == (shouldHide ? 1 : 0) && opens == (shouldHide ? 0 : 1),"hotkey hides only the frontmost target; stopped/background apps open once")
            _ = try await toggling.open(openingEntry,url:appURL)
            check(opens == (shouldHide ? 1 : 2) && hides == (shouldHide ? 1 : 0),"explicit search/CLI open never hides even a frontmost app")
        }
        var refusedHideRequests = 0
        let refusingHide = ApplicationOpening(running:{_ in [currentProcess]},request:{_,_ in refusedHideRequests += 1;return currentProcess},frontmostPID:{currentProcess.processIdentifier},hide:{_ in false},hidden:{_ in false},pause:{})
        do { _ = try await refusingHide.toggle(openingEntry,url:appURL);check(false,"failed hide must be reported") }
        catch { check(refusedHideRequests == 0 && error.localizedDescription == "Could not confirm that Fixture App was hidden.","failed hide never falls through into an open") }
        var delayedHidden = false,delayedHides = 0,delayedOpens = 0,hidePolls = 0
        let delayedToggle = ApplicationOpening(running:{_ in [currentProcess]},request:{_,_ in delayedOpens += 1;delayedHidden = false;return currentProcess},frontmostPID:{currentProcess.processIdentifier},hide:{_ in delayedHides += 1;return false},hidden:{_ in delayedHidden},pause:{hidePolls += 1;if hidePolls % 3 == 0 { delayedHidden = true }})
        for _ in 0..<3 {
            let didHide = try await delayedToggle.toggle(openingEntry,url:appURL)
            check(didHide && delayedHidden,"false dispatch return is accepted only after delayed hidden observation")
            let didHideAgain = try await delayedToggle.toggle(openingEntry,url:appURL)
            check(!didHideAgain && !delayedHidden,"a hidden target opens even when frontmost metadata still names its PID")
        }
        check(delayedHides == 3 && delayedOpens == 3 && hidePolls == 9,"repeated hide/show dispatches exactly once per press")
        var misleadingHideRequests = 0
        let misleadingHide = ApplicationOpening(running:{_ in [currentProcess]},request:{_,_ in misleadingHideRequests += 1;return currentProcess},frontmostPID:{currentProcess.processIdentifier},hide:{_ in true},hidden:{_ in false},pause:{})
        do { _ = try await misleadingHide.toggle(openingEntry,url:appURL);check(false,"dispatch success alone must not establish hide success") }
        catch { check(misleadingHideRequests == 0,"unconfirmed hide remains a bounded failure without a second operation") }
        let systemSuite="WindowFactory.SystemCommandsTest.\(UUID().uuidString)"
        let isolatedSystemDefaults=UserDefaults(suiteName:systemSuite)!
        defer {isolatedSystemDefaults.removePersistentDomain(forName:systemSuite)}
        let systemPreferences=FactoryPreferences(defaults:isolatedSystemDefaults)
        var systemActions: [OptionalCommand]=[]
        let system=SystemCommands(preferences:systemPreferences,store:systemPreferences.shortcuts,defaults:isolatedSystemDefaults,backend:SystemCommandBackend(perform:{systemActions.append($0)}),live:false,others:{[]})
        check(system.shortcuts.map{ $0.command } == [.emoji,.fileSearch,.keyboardViewer,.sleep],"four native commands have independent owners")
        check(system.shortcuts.allSatisfy{$0.chord == nil && !$0.active},"new system commands never claim shortcuts implicitly")
        try system.restorePreference()
        check(system.active && systemActions.isEmpty,"enabling the group does not dispatch actions, especially Sleep")
        let emojiKey=system.shortcuts.first{$0.command == .emoji}!,fileKey=system.shortcuts.first{$0.command == .fileSearch}!
        let f16=ShortcutChord(key:106,modifiers:0,name:"F16")
        try emojiKey.set(f16)
        do {try fileKey.set(f16);check(false,"system shortcut collision must fail")}catch{check(fileKey.chord == nil,"system commands share collision checks and preserve old assignment")}
        do {try fileKey.set(ShortcutDefinition.all[0].standard);check(false,"window-control collision must fail")}catch{check(fileKey.chord == nil,"system commands cannot claim existing geometry bindings")}
        let systemMenu=system.makeMenu()
        check(systemMenu.items.map(\.title) == ["Emoji & Symbols","Search Files","Keyboard Viewer","Sleep"],"native actions are available without a keyboard assignment")
        check(systemMenu.items[0].keyEquivalent == f16.menuKeyEquivalent && systemMenu.items[0].toolTip == "F16","system menu displays the saved shortcut")
        try system.setEnabled(false)
        check(!system.active && system.shortcuts.allSatisfy{!$0.active} && emojiKey.chord == f16,"group toggle releases only system shortcuts while retaining their assignments")
        check(systemPreferences.launcherEnabled,"system toggle does not disable the library launcher")
        try system.setEnabled(true)
        check(emojiKey.active,"group re-enable restores its saved binding")
        reference.systemCommands=system;reference.optionalCommands=system.shortcuts;reference.refresh()
        check(referenceText.string.contains("SYSTEM COMMANDS  [On]") && referenceText.string.contains("Keyboard Viewer"),"shortcut reference includes native command state and rows")
        settings.systemCommands=system;settings.shortcutEditor.optionalCommands=system.shortcuts
        settings.shortcutEditor.groups.selectItem(withTitle:"System Commands")
        _ = NSApp.sendAction(settings.shortcutEditor.groups.action!,to:settings.shortcutEditor.groups.target,from:settings.shortcutEditor.groups)
        check(allViews(settings.shortcutEditor.view).compactMap{$0 as? NSTableView}.first?.numberOfRows == 4,"System Commands is a separate settings group with four recorder rows")
        system.run(.sleep)
        for _ in 0..<20 where system.isBusy {await Task.yield()}
        check(systemActions == [.sleep] && !system.isBusy,"Sleep routes only to the injected fixture backend during tests")
        system.blocked={true};system.run(.emoji)
        check(systemActions == [.sleep],"blocked operations never dispatch a system action")
        var searchPosts=0,modifierPauses=0
        let nativeSearch=NativeFileSearch(allowed:{true},modifiersHeld:{modifierPauses<3},post:{searchPosts += 1},pause:{modifierPauses += 1})
        try await nativeSearch.show()
        check(searchPosts == 1 && modifierPauses == 3,"Finder search waits for physical modifiers to release then dispatches once")
        let deniedSearch=NativeFileSearch(allowed:{false},modifiersHeld:{false},post:{searchPosts += 1},pause:{})
        do {try await deniedSearch.show();check(false,"untrusted event dispatch must fail")}catch{check(searchPosts == 1,"missing access never posts input or requests permission")}
        let heldSearch=NativeFileSearch(allowed:{true},modifiersHeld:{true},post:{searchPosts += 1},pause:{})
        do {try await heldSearch.show();check(false,"held modifiers must time out")}catch{check(searchPosts == 1,"held shortcut cannot cause duplicate or delayed search input")}
        system.stop()
        reference.stop()
        settings.stop()
        print("native switcher panel: \(assertions) assertions passed; no windows shown or controlled")
    }

    @MainActor static func checkLayoutEditing(recipes: [Recipe],registry: AdapterRegistry,defaults: UserDefaults,
                                             check: (Bool,String) -> Void) throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("wf-layouts-"+UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let store = try LayoutStore(url:root.appendingPathComponent("layouts.json"))
        for recipe in recipes { try store.save(recipe,replace:false) }
        let prefs = FactoryPreferences(defaults:defaults)
        let priorOrder = prefs.layoutOrder
        defer { prefs.layoutOrder = priorOrder }
        prefs.layoutOrder = ["C","B","A"]
        let keys = LayoutShortcuts(defaults:defaults,store:prefs.shortcuts,live:false)
        let send = OptionalCommandShortcut(command:.sendRight,defaults:defaults,store:prefs.shortcuts,live:false,others:{ [] })
        keys.others = { send.reserved }
        let ui = LibraryWindow(store:store,registry:registry,preview:false,preferences:prefs)
        defer { ui.stop() }
        ui.layoutKeys = keys
        ui.reload(select:"B")
        let chord = ShortcutChord(key:16,modifiers:ShortcutChord.hyper,name:"Y")
        keys.setEnabled(true)
        try keys.set(chord,for:"B")
        var invoked: [String] = []
        keys.establish = { invoked.append($0) }
        for (value,name) in [(chord,"C"),(send.definition.standard,"B"),(ShortcutDefinition.all[0].standard,"B")] {
            do { try keys.set(value,for:name);check(false,"clashes must fail") }
            catch { check(keys.info.count == 1 && keys.chord("B") == chord,"conflict retains shortcut") }
        }
        let row = ui.table.view(atColumn:0,row:ui.table.selectedRow,makeIfNecessary:true) as! LayoutRowView
        check(row.recorder?.attributedTitle.string == chord.label && ui.layoutRecorder(for:"A")?.attributedTitle.string == "",
              "assigned shortcut is visible and an unassigned row stays clear until hover")
        ui.renameLayout()
        check(ui.editingLayout && !ui.canNavigate,"inline edit owns list keys")
        ui.nameEdit?.field.stringValue = "Changed"
        ui.finishRename(save:false)
        check(!ui.editingLayout && ui.selected?.name == "B","Escape preserves name")
        for invalid in [" ","C"] {
            do { try ui.rename("B",to:invalid);check(false,"invalid rename must fail") }
            catch { check(keys.chord("B") == chord && prefs.layoutOrder == ["C","B","A"],"invalid edits retain order and key") }
        }
        ui.renameLayout()
        let editor = ui.nameEdit!.field
        editor.stringValue = " Project "
        editor.currentEditor()?.string = " Project "
        let enter = NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:[],timestamp:0,windowNumber:0,context:nil,characters:"",charactersIgnoringModifiers:"",isARepeat:false,keyCode:36)!
        check(ui.handle(enter) && ui.task == nil,"Return commits the edit without restoring")
        check(ui.selected?.name == "Project" && prefs.layoutOrder == ["C","Project","A"],"rename preserves selection and order")
        check(store.catalog.recipes["Project"]?.windows == recipes[1].windows,"rename preserves recipe")
        keys.invoke(73)
        check(invoked == ["Project"] && keys.chord("B") == nil,"shortcut follows rename")
        let reloaded = LayoutShortcuts(defaults:defaults,store:prefs.shortcuts,live:false)
        try reloaded.load(names:Set(store.catalog.recipes.keys))
        check(reloaded.chord("Project") == chord,"renamed shortcut survives restart")
        keys.setEnabled(false); keys.invoke(73)
        check(invoked.count == 1 && keys.info.first?.active == false,"Library disabled releases layout keys")
        keys.setEnabled(true)
        let recorder = ui.layoutRecorder(for:"Project")!
        try recorder.clearChord?()
        check(keys.info.isEmpty && store.catalog.recipes.count == 3,"clear only removes the shortcut")
        try keys.set(chord,for:"Project")
        try ui.removeLayout("Project")
        keys.invoke(73)
        check(invoked.count == 1 && keys.info.isEmpty && prefs.layoutOrder == ["C","A"],"delete removes key and order entry")
    }
}
