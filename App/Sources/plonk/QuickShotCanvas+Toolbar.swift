import AppKit

extension QuickShotCanvas {
    func handle(_ command: ShotKeyCommand) {
        if command == .selectDisplay { onSelectDisplay?(false); return }
        if command == .cancel, marks.isTrackingStep {
            marks.cancelStep()
            refresh()
            return
        }
        if command == .cancel, marks.draft != nil {
            if !marks.input.hasMarkedText { marks.finishText() }
            return
        }
        if let action = command.toolbarAction { perform(action) }
    }

    func perform(_ action: QuickShotToolbar.Action) {
        switch action {
        case .undo, .redo:
            marks.stepHistory(redo: action == .redo)
            marks.input.restoreFocus()
        case .tool(let choice):
            marks.selectTool(annotation.tool == choice ? nil : choice, in: annotation)
            if let window {
                if !window.isKeyWindow { window.makeKey() }
                window.makeFirstResponder(self)
            }
        case .scroll:
            if scrollSelection != nil { onScroll?() }
            return
        case .cancel:
            guard case .mark(let drag) = gesture, marks.interaction.live?.kind == .mosaic else { onCancel?(); return }
            drag.cancel()
            gesture = nil
        case .output(let action):
            guard hasSelection, !isTrackingPointer, action != .pin || pinMode != nil else { return }
            marks.interaction.finishSizeEditing()
            if action != .editor {
                marks.finishText()
                window?.makeFirstResponder(self)
            }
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
