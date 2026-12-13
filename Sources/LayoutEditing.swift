import AppKit

@MainActor
extension LibraryWindow {
    func layoutRecorder(for name: String) -> ShortcutRecorder? {
        guard !preview, let keys = layoutKeys else { return nil }
        let definition = ShortcutDefinition(id:"layout."+name,title:"Establish "+name,group:.library,index:0,
            standard:ShortcutChord(key:0,modifiers:0,name:""))
        let recorder = ShortcutRecorder(definition,manager:nil,read:{ keys.chord(name) },
            save:{ try keys.set($0,for:name) })
        recorder.clearChord = { try keys.set(nil,for:name) }
        recorder.canStart = { [weak self] in
            guard let self, canNavigate, let row = filtered.firstIndex(where:{ $0.name == name }) else { return false }
            quickLook.close()
            table.selectRowIndexes(IndexSet(integer:row),byExtendingSelection:false)
            return true
        }
        recorder.finished = { [weak self,weak recorder] in
            guard let self, window.firstResponder === recorder else { return }
            window.makeFirstResponder(table)
        }
        if let issue = keys.failures[name] { recorder.toolTip = issue }
        recorder.prepareInline()
        return recorder
    }

    @objc func recordLayoutShortcut() {
        guard canNavigate, selected != nil else { return }
        table.scrollRowToVisible(table.selectedRow)
        let cell = table.view(atColumn:0,row:table.selectedRow,makeIfNecessary:true) as? LayoutRowView
        cell?.recorder?.start()
    }
    @objc func renameLayout() { editLayoutName(table.selectedRow) }
    func editLayoutName(_ row: Int) {
        guard !preview, canNavigate, filtered.indices.contains(row) else { return }
        quickLook.close()
        table.selectRowIndexes(IndexSet(integer:row),byExtendingSelection:false)
        table.scrollRowToVisible(row)
        guard let cell = table.view(atColumn:0,row:row,makeIfNecessary:true) as? LayoutRowView else { return }
        let field = cell.nameLabel
        nameEdit = (field,filtered[row].name)
        field.isEditable = true
        field.delegate = self
        field.isBezeled = true
        field.selectText(nil)
    }

    func controlTextDidEndEditing(_ notification: Notification) {
        guard let edit = nameEdit, notification.object as? NSTextField === edit.field else { return }
        finishRename(save:true)
    }
    func finishRename(save: Bool) {
        guard let (field,original) = nameEdit else { return }
        nameEdit = nil
        let value = field.currentEditor()?.string ?? field.stringValue
        field.delegate = nil
        field.abortEditing()
        field.isEditable = false
        field.isSelectable = false
        field.isBezeled = false
        field.stringValue = original
        guard save else { return }
        do { try rename(original,to:value) }
        catch { status.stringValue = error.localizedDescription; updateButtons() }
    }

    // The UI and agent share these catalog mutations. Change local associations
    // only when the store has accepted the new name.
    func rename(_ old: String,to proposed: String) throws {
        let new = try Recipe.normalizedName(proposed)
        guard old != new else { return }
        let order = LibraryPresentation.ordered(Array(store.catalog.recipes.values),savedOrder:preferences.layoutOrder,query:"")
        try store.rename(old,to:new)
        preferences.layoutOrder = order.map { $0.name == old ? new : $0.name }
        layoutKeys?.renamed(old,to:new)
        status.stringValue = ""
        reload(select:new)
        if selected?.name != new && task == nil {
            search.stringValue = ""
            reload(select:new)
        }
    }
    func removeLayout(_ name: String) throws {
        let chord = layoutKeys?.chord(name)
        if chord != nil { try layoutKeys?.set(nil,for:name) }
        do { try store.delete(name) }
        catch {
            if let chord { try layoutKeys?.set(chord,for:name) }
            throw error
        }
        preferences.layoutOrder = preferences.layoutOrder.filter { $0 != name }
        reload()
    }
}
