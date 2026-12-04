import AppKit

extension QuickShotCanvas {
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
            controls.place(over: geometry.viewRect(selection), annotation: self.annotation, marks: marks)
        }
    }

    func selectDimension(at point: CGPoint) -> Bool {
        controls.dimensions.selectField(at: point)
    }
    func handlesStyleClick(at windowPoint: CGPoint) -> Bool {
        controls.handlesStyleClick(at: convert(windowPoint, from: nil))
    }

    func restoreFocusAfterStyleClick() {
        if annotation.tool != .text { window?.makeFirstResponder(self) }
    }

    func refresh() {
        controls.toolbar.update(tool: annotation.tool, canUndo: marks.canUndo, canRedo: marks.canRedo)
        if fixed {
            let frame = controls.placeFixed(imageSize: bitmap.displaySize, annotation: annotation, marks: marks)
            backdrop.frame = frame
            markup.frame = frame
            markup.show(marks, clippedTo: markup.bounds, pixelSelection: selection)
            marks.input.setViewport(image: frame, clip: frame)
            return
        }

        let draft = drawingRegion
        let frame = regionFrame
        backdrop.selection = frame
        markup.show(marks, clippedTo: draft == nil ? frame : nil, pixelSelection: selection)
        marks.input.setViewport(image: backdrop.frame, clip: frame ?? .zero)
        controls.showRegion(selection != nil && draft == nil)
        guard draft == nil, let selection, let frame else { return }
        controls.dimensions.update(size: selection.size, locked: aspectRatio != nil)
        controls.place(over: frame, annotation: annotation, marks: marks)
    }
}
