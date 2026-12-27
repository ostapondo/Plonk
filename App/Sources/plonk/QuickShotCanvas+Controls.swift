import AppKit

extension QuickShotCanvas {
    var markCursor: NSCursor { annotation.tool == .text ? .iBeam : .crosshair }

    func press(at point: CGPoint) -> QuickShotPress {
        let inside = selection.map { geometry.viewRect($0).contains(point) } ?? false
        if inside, annotation.tool == .mosaic { return .mark }
        let handle = selection.map { geometry.handle(at: point, of: $0) } ?? .zero
        return QuickShotPress(
            handle: handle, insideSelection: inside, coversDisplay: selection == mosaicSource.viewport,
            drawing: annotation.tool != nil, marksExist: marksAnywhere?() ?? hasMarks)
    }

    var selectedCrop: ShotCrop? {
        selection.flatMap {
            ShotCrop(
                bitmap: bitmap, rect: $0, history: marks.history, selectedID: marks.selectedMark,
                textDraft: marks.textDraft, scrollable: scrollableResult)
        }
    }

    func configureDimensions() {
        let dimensions = controls.dimensions
        dimensions.canvas = self
        dimensions.onResize = { [weak self] value, horizontal in
            guard let self, let selection else { return }
            let resized = geometry.resize(
                selection, dimension: CGFloat(value), horizontal: horizontal,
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
            controls.place(
                over: geometry.viewRect(selection), on: bounds, annotation: self.annotation, marks: marks,
                viewWidth: markup.frame.width)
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
        return marks.clickText(
            at: point, count: count, image: markup.frame, clip: clip,
            captureWidth: bitmap.displaySize.width, session: annotation)
    }

    func restoreFocusAfterStyleClick() {
        if annotation.tool == .text || annotation.tool == .stepNumber {
            if !(window?.firstResponder is NSTextView) { marks.input.restoreFocus() }
        } else {
            window?.makeFirstResponder(self)
        }
    }

    var annotationViewport: AnnotationViewport {
        AnnotationViewport(
            image: markup.frame, clip: fixed ? markup.frame : regionFrame ?? .zero, pixels: mosaicSource.viewport)
    }

    func refresh() {
        controls.toolbar.update(
            tool: annotation.tool, canUndo: marks.canUndo, canRedo: marks.canRedo,
            nextStepNumber: marks.history.nextStepNumber)
        if fixed {
            let frame: CGRect
            if let previewFrame {
                frame = previewFrame
                controls.placeAroundWindow(frame, annotation: annotation, marks: marks)
            } else {
                frame = controls.placeFixed(imageSize: bitmap.displaySize, annotation: annotation, marks: marks)
            }
            markup.frame = frame
            marks.updateViewport(image: frame, clip: frame)
            markup.show(
                marks, clippedTo: markup.bounds, pixelSelection: selection,
                selection: annotation.selection(for: marks.interaction))
            return
        }

        let draft = drawingRegion
        let frame = regionFrame
        marks.updateViewport(image: markup.frame, clip: frame ?? .zero)
        markup.show(
            marks, clippedTo: draft == nil ? frame : nil, pixelSelection: selection,
            selection: annotation.selection(for: marks.interaction),
            backdrop: frame == nil ? windowOutlines : QuickShotBackdrop(selection: frame))
        controls.showRegion(selection != nil && draft == nil)
        guard draft == nil, let selection, let frame else { return }
        controls.dimensions.update(size: selection.size, locked: aspectRatio != nil)
        controls.place(over: frame, on: bounds, annotation: annotation, marks: marks, viewWidth: markup.frame.width)
    }
}
