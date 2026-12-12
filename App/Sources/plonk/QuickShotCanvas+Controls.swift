import AppKit

extension QuickShotCanvas {
    var stepClip: CGRect { (fixed ? markup.frame : regionFrame) ?? .zero }

    func handle(_ command: ShotKeyCommand) {
        if command == .selectDisplay { onSelectDisplay?(false); return }
        if command == .activateStepNumber {
            guard hasSelection, !isTrackingPointer, annotation.tool != .stepNumber else { return }
            perform(.tool(.stepNumber))
            return
        }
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
            marks.history.finishHighlightStyleEditing()
            marks.selectTool(annotation.tool == choice ? nil : choice, in: annotation)
            if let window {
                if !window.isKeyWindow { window.makeKey() }
                window.makeFirstResponder(self)
            }
        case .cancel:
            guard cancelMosaicGesture() else { onCancel?(); return }
        case .output(let action):
            guard hasSelection, !isTrackingPointer, action != .pin || pinMode != nil else { return }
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

    var selectedCrop: ShotCrop? {
        selection.flatMap { ShotCrop(bitmap: bitmap, rect: $0, history: marks.history, textDraft: marks.textDraft) }
    }

    func configureDimensions() {
        let dimensions = controls.dimensions
        dimensions.canvas = self
        dimensions.onResize = { [weak self] value, horizontal in
            guard let self, let selection else { return }
            let resized = geometry.resize(selection, dimension: CGFloat(value), horizontal: horizontal,
                                          ratio: aspectRatio)
            self.selection = resized
            refresh()
            if Int(horizontal ? resized.width : resized.height) != value {
                HUD.shared.show(.shotSelectionFitted(Int(resized.width), Int(resized.height)))
            }
        }
        dimensions.onToggleLock = { [weak self] in
            guard let self, let selection else { return }
            aspectRatio = aspectRatio == nil ? selection.width / selection.height : nil
            refresh()
        }
        dimensions.onSizeChange = { [weak self] in
            guard let self, let selection, !controls.dimensions.isHidden else { return }
            controls.place(over: geometry.viewRect(selection), on: bounds, annotation: self.annotation, marks: marks)
        }
    }

    func selectDimension(at point: CGPoint) -> Bool {
        controls.dimensions.selectField(at: point) {
            if marks.draft?.step != nil { marks.finishText() }
        }
    }
    func handlesStyleClick(at windowPoint: CGPoint) -> Bool {
        controls.handlesStyleClick(at: convert(windowPoint, from: nil))
    }

    func handleTextClick(at point: CGPoint, count: Int) -> Bool {
        guard let clip = fixed ? markup.frame : regionFrame else { return false }
        return marks.clickText(at: point, count: count, image: markup.frame, clip: clip,
                               captureWidth: bitmap.displaySize.width, session: annotation)
    }

    func restoreFocusAfterStyleClick() {
        if annotation.tool == .text {
            if !(window?.firstResponder is NSTextView) { marks.input.restoreFocus() }
        } else {
            if annotation.tool == .stepNumber { marks.finishText() }
            window?.makeFirstResponder(self)
        }
    }

    func refresh() {
        controls.toolbar.update(tool: annotation.tool, canUndo: marks.canUndo, canRedo: marks.canRedo,
                                nextStepNumber: marks.history.nextStepNumber)
        if fixed {
            let frame = controls.placeFixed(imageSize: bitmap.displaySize, annotation: annotation, marks: marks)
            markup.frame = frame
            marks.updateViewport(image: frame, clip: frame)
            markup.show(marks, clippedTo: markup.bounds, pixelSelection: selection)
            return
        }

        let draft = drawingRegion
        let frame = regionFrame
        marks.updateViewport(image: markup.frame, clip: frame ?? .zero)
        markup.show(marks, clippedTo: draft == nil ? frame : nil, pixelSelection: selection,
                    backdrop: QuickShotBackdrop(selection: frame))
        controls.showRegion(selection != nil && draft == nil)
        guard draft == nil, let selection, let frame else { return }
        controls.dimensions.update(size: selection.size, locked: aspectRatio != nil)
        controls.place(over: frame, on: bounds, annotation: annotation, marks: marks)
    }
}
