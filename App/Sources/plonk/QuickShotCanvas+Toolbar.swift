import AppKit

extension QuickShotCanvas {
    func handle(_ command: ShotKeyCommand) {
        if command == .selectDisplay { onSelectDisplay?(false); return }
        if let action = command.toolbarAction { perform(action) }
    }

    func perform(_ action: QuickShotToolbar.Action) {
        window?.makeFirstResponder(self)
        switch action {
        case .tool(let choice): annotation.tool = annotation.tool == choice ? nil : choice
        case .scroll:
            if scrollSelection != nil { onScroll?() }
            return
        case .undo: history.undo()
        case .redo: history.redo()
        case .cancel:
            guard history.live?.kind == .mosaic else { onCancel?(); return }
            history.cancel()
            gesture = nil
        case .output(let action):
            guard hasSelection, gesture == nil else { return }
            guard let crop = selectedCrop else {
                HUD.shared.show(.shotEditorRenderFailed)
                return
            }
            onOutput?(action, crop)
            return
        }
        refresh()
    }
}
