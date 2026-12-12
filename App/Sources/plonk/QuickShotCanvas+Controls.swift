import AppKit

extension QuickShotCanvas {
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
        controls.dimensions.selectField(at: point)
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
            window?.makeFirstResponder(self)
        }
    }

    func updateStyle(_ styles: AnnotationStyles) {
        if annotation.tool == .regionHighlight, styles.regionHighlight != annotation.styles.regionHighlight {
            marks.history.applyRegionHighlightStyle(styles.regionHighlight, pixelWidth: bitmap.size.width)
        }
        if annotation.tool == .regionHighlight || marks.history.selectedShape != nil {
            refresh(styles: styles)
        }
    }

    func beginMark(at point: CGPoint, count: Int) -> QuickShotGesture? {
        if annotation.tool == .text, handleTextClick(at: point, count: count) { return nil }
        marks.deselectText()
        let start = ImageFit.unitPoint(point, in: markup.frame)
        guard annotation.beginMark(in: &marks.history, at: start, viewWidth: markup.frame.width,
                                   pixelWidth: bitmap.size.width) else { return nil }
        return .mark(from: point, dragged: false)
    }

    func refresh(styles: AnnotationStyles? = nil) {
        let controlsSelection = annotation.selection(for: marks.history, styles: styles)
        controls.toolbar.update(tool: annotation.tool, canUndo: marks.canUndo, canRedo: marks.canRedo)
        if fixed {
            let frame = controls.placeFixed(imageSize: bitmap.displaySize, annotation: annotation, marks: marks)
            markup.frame = frame
            markup.show(marks, clippedTo: markup.bounds, pixelSelection: selection, selection: controlsSelection)
            marks.input.setViewport(image: frame, clip: frame)
            return
        }

        let draft = drawingRegion
        let frame = regionFrame
        markup.show(marks, clippedTo: draft == nil ? frame : nil, pixelSelection: selection,
                    selection: controlsSelection, backdrop: QuickShotBackdrop(selection: frame))
        marks.input.setViewport(image: markup.frame, clip: frame ?? .zero)
        controls.showRegion(selection != nil && draft == nil)
        guard draft == nil, let selection, let frame else { return }
        controls.dimensions.update(size: selection.size, locked: aspectRatio != nil)
        controls.place(over: frame, on: bounds, annotation: annotation, marks: marks)
    }
}
