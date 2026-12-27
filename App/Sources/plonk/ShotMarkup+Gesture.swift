import AppKit

extension ShotMarkup {
    private func hit(
        at point: CGPoint, in viewport: AnnotationViewport, tool: Annotation.Kind?,
        allowsDrawing: Bool
    ) -> AnnotationHitTest.Hit? {
        guard let local = viewport.localPoint(point) else { return nil }
        return interaction.hitTest.hit(
            at: local, size: viewport.imageFrame.size, viewport: viewport.pixelViewport,
            allowsText: tool == .text || (tool == .stepNumber && allowsDrawing),
            drawing: tool != nil)
    }

    func editCursor(
        at point: CGPoint, in viewport: AnnotationViewport, tool: Annotation.Kind? = nil,
        allowsDrawing: Bool = true
    ) -> NSCursor? {
        hit(at: point, in: viewport, tool: tool, allowsDrawing: allowsDrawing)?.target.cursor()
    }

    @discardableResult
    func beginGesture(
        at point: CGPoint, clicks: Int, in viewport: AnnotationViewport, session: ShotAnnotationState,
        captureWidth: CGFloat, allowsDrawing: Bool = true
    ) -> Bool {
        guard !isTrackingGesture else { return true }
        guard viewport.clip.contains(point) else {
            deselect()
            return false
        }
        interaction.finishSizeEditing()
        let hit = hit(at: point, in: viewport, tool: session.tool, allowsDrawing: allowsDrawing)
        let action = AnnotationPress(hit: hit, tool: session.tool, clicks: clicks, allowsDrawing: allowsDrawing)
        let image = viewport.imageFrame
        if hit?.mark.kind == .stepNumber, session.tool != .stepNumber { session.tool = .stepNumber }
        func placement(onlyOnClick: Bool) -> AnnotationGesture.Mode {
            .placeStep(color: session.stepColor, diameter: session.stepDiameter, onlyOnClick: onlyOnClick)
        }
        let mode: AnnotationGesture.Mode
        switch action {
        case .edit(let hit, let placeStepOnClick):
            interaction.beginEdit(hit, at: point, in: viewport)
            hit.target.cursor(dragging: true).set()
            mode = placeStepOnClick ? placement(onlyOnClick: true) : .mark
        case .editNote(let mark):
            beginText(mark, caretAt: nil)
            markupChanged()
            return true
        case .placeStep:
            interaction.select(nil)
            mode = placement(onlyOnClick: false)
        case .text:
            return clickText(
                at: point, count: clicks, image: image, clip: viewport.clip,
                captureWidth: captureWidth, session: session)
        case .draw, .unhandled:
            interaction.select(nil)
            if clicks >= 2, session.tool != .text,
                clickText(
                    at: point, count: clicks, image: image, clip: viewport.clip,
                    captureWidth: captureWidth, session: session)
            {
                return true
            }
            guard case .draw = action,
                session.beginMark(
                    in: &interaction, at: viewport.unitPoint(point), viewWidth: image.width,
                    pixelWidth: viewport.pixelViewport.width)
            else { return false }
            mode = .mark
        }
        gesture = AnnotationGesture(
            start: point, viewport: viewport, session: session, captureWidth: captureWidth, mode: mode)
        return true
    }

    func dragGesture(to point: CGPoint, shift: Bool) {
        guard var gesture else { return }
        gesture.drag(to: point, shift: shift, in: &interaction)
        self.gesture = gesture
    }

    @discardableResult
    func updateShift(_ shift: Bool) -> Bool {
        guard let gesture else { return false }
        return interaction.updateShiftConstraint(in: shift ? gesture.viewport.pixelViewport.size : nil)
    }

    @discardableResult
    func cancelGesture() -> Bool {
        guard isTrackingGesture else { return false }
        gesture = nil
        interaction.cancel()
        return true
    }

    func endGesture(at point: CGPoint, shift: Bool, clicks: Int, mosaicClip: CGRect? = nil) {
        guard let gesture else { return }
        self.gesture = nil
        let viewport = gesture.viewport
        let nearStart = gesture.nearStart(point)
        let click = !gesture.moved && nearStart
        if case .placeStep(let color, let diameter, let onlyOnClick) = gesture.mode, !onlyOnClick || click {
            interaction.cancel()
            let step = interaction.placeStep(
                at: viewport.unitPoint(gesture.start), color: color,
                captureWidth: gesture.captureWidth, diameter: diameter)
            beginText(step, caretAt: nil)
            markupChanged()
            return
        }
        guard let mark = interaction.live else { return }
        let editing = interaction.dragTarget != nil
        if click, !editing || (clicks >= 2 && selectedText != nil),
            clickText(
                at: gesture.start, count: clicks, image: viewport.imageFrame, clip: viewport.clip,
                captureWidth: gesture.captureWidth, session: gesture.session)
        {
            interaction.cancel()
            return
        }
        let freehand = !editing && gesture.moved && mark.kind.tracksEveryPoint
        let release = nearStart && !freehand ? gesture.start : point
        interaction.end(
            at: viewport.unitPoint(release), constrainedIn: shift ? viewport.pixelViewport.size : nil,
            mosaicSource: mosaicSource, mosaicClip: mosaicClip)
    }
}
