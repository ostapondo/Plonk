import AppKit

@MainActor
struct AnnotationGesture {
    let start: CGPoint
    let viewport: AnnotationViewport
    let marks: ShotMarkup
    let session: ShotAnnotationState
    let captureWidth: CGFloat
    var placesStepOnClick = false
    private(set) var moved = false

    private var editing: Bool { marks.interaction.dragTarget != nil }

    private var previewsImmediately: Bool {
        let kind = marks.interaction.live?.kind
        return editing || kind == .mosaic || kind?.drawsLineSegment == true
    }

    private func distance(to point: CGPoint) -> CGFloat {
        hypot(point.x - start.x, point.y - start.y)
    }

    mutating func drag(to point: CGPoint, shift: Bool) {
        guard marks.interaction.live != nil else { return }
        let distance = distance(to: point)
        moved = moved || distance >= 1
        guard moved || previewsImmediately else { return }
        marks.interaction.drag(to: viewport.unitPoint(point), constrainedIn: shift ? viewport.pixelViewport.size : nil)
    }

    func cancel() {
        marks.interaction.cancel()
    }

    @discardableResult
    func updateShift(_ shift: Bool) -> Bool {
        marks.interaction.updateShiftConstraint(in: shift ? viewport.pixelViewport.size : nil)
    }

    func end(at point: CGPoint, shift: Bool, clicks: Int, mosaicClip: CGRect? = nil) {
        guard marks.interaction.live != nil else { return }
        let nearStart = distance(to: point) < 1
        if placesStepOnClick, !moved, nearStart {
            marks.interaction.cancel()
            marks.beginStep(at: start, count: clicks, image: viewport.imageFrame,
                            captureWidth: captureWidth, session: session)
            marks.endStep(at: point, image: viewport.imageFrame, clip: viewport.clip)
            return
        }
        if !moved, nearStart, !editing || (clicks >= 2 && marks.selectedText != nil),
           marks.clickText(at: start, count: clicks, image: viewport.imageFrame, clip: viewport.clip,
                           captureWidth: captureWidth, session: session) {
            marks.interaction.cancel()
            return
        }
        let freehand = !editing && moved && marks.interaction.live?.kind.tracksEveryPoint == true
        let release = nearStart && !freehand ? start : point
        marks.interaction.end(at: viewport.unitPoint(release), constrainedIn: shift ? viewport.pixelViewport.size : nil,
                              mosaicSource: marks.mosaicSource, mosaicClip: mosaicClip)
    }
}

extension ShotMarkup {
    func editCursor(at point: CGPoint, in viewport: AnnotationViewport, tool: Annotation.Kind? = nil) -> NSCursor? {
        guard let local = viewport.localPoint(point) else { return nil }
        return interaction.hitTest.hit(at: local, size: viewport.imageFrame.size, viewport: viewport.pixelViewport,
                                       allowsText: tool == .text || tool == .stepNumber, drawing: tool != nil)?.target.cursor()
    }

    func beginGesture(at point: CGPoint, clicks: Int, in viewport: AnnotationViewport, session: ShotAnnotationState,
                      captureWidth: CGFloat, allowsDrawing: Bool = true) -> AnnotationGesture? {
        guard let local = viewport.localPoint(point) else {
            deselect()
            return nil
        }
        interaction.finishSizeEditing()
        let placesStep = session.tool == .stepNumber && allowsDrawing
        let size = viewport.imageFrame.size
        let hit = interaction.hitTest.hit(at: local, size: size, viewport: viewport.pixelViewport,
                                          allowsText: session.tool == .text || placesStep, drawing: session.tool != nil)
        if let mark = hit?.mark, mark.kind == .stepNumber {
            beginStep(at: point, count: clicks, image: viewport.imageFrame, captureWidth: captureWidth,
                      session: session, existing: mark)
            return nil
        }
        if placesStep {
            if hit?.mark.kind == .text {
                clickText(at: point, count: clicks, image: viewport.imageFrame, clip: viewport.clip,
                          captureWidth: captureWidth, session: session)
                return nil
            }
            if hit == nil {
                beginStep(at: point, count: clicks, image: viewport.imageFrame, captureWidth: captureWidth, session: session)
                return nil
            }
        }
        var gesture = AnnotationGesture(start: point, viewport: viewport, marks: self, session: session,
                                        captureWidth: captureWidth)
        if interaction.beginEdit(hit, at: local, size: size, viewport: viewport.pixelViewport) {
            if placesStep, case .body? = hit { gesture.placesStepOnClick = true }
            interaction.dragTarget?.cursor(dragging: true).set()
            return gesture
        }
        if (session.tool == .text && allowsDrawing) || (session.tool != .text && clicks >= 2),
           clickText(at: point, count: clicks, image: viewport.imageFrame, clip: viewport.clip,
                     captureWidth: captureWidth, session: session) { return nil }
        guard allowsDrawing, session.beginMark(in: &interaction, at: viewport.unitPoint(point),
                                              viewWidth: viewport.imageFrame.width,
                                              pixelWidth: viewport.pixelViewport.width) else { return nil }
        return gesture
    }
}
