import CoreGraphics

struct AnnotationHistory {
    private(set) var annotations: [Annotation] = []
    private var redoStack: [Annotation] = []
    private(set) var live: Annotation?
    private var lastDragPoint: CGPoint?

    var canUndo: Bool { !annotations.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    /// `viewWidth` is how wide the image is drawn on screen, in points: a width is what the
    /// stroke looks like while drawing, so 4 reads the same on a Retina and a standard display.
    mutating func begin(_ kind: Annotation.Kind, at point: CGPoint, style: AnnotationStyle, viewWidth: CGFloat) {
        begin(kind, at: point, color: style.color.index, width: Double(style.width) / Double(max(viewWidth, 1)))
    }

    mutating func begin(_ kind: Annotation.Kind, at point: CGPoint, color: Int, width: Double) {
        lastDragPoint = nil
        live = Annotation(kind: kind, points: [point], colorIndex: color, width: width)
    }

    mutating func beginMosaic(at point: CGPoint, blockSize: Int) {
        lastDragPoint = nil
        live = Annotation(kind: .mosaic, points: [point], colorIndex: 0, width: 0, mosaicBlockSize: blockSize)
    }

    mutating func drag(to point: CGPoint, constrainedIn imageSize: CGSize? = nil) {
        guard var mark = live, let start = mark.points.first else { return }
        lastDragPoint = point
        if mark.kind.tracksEveryPoint {
            guard mark.points.last != point else { return }
            mark.points.append(point)
        } else {
            let end: CGPoint
            if let imageSize, let constraint = mark.kind.shiftConstraint {
                end = constraint.endpoint(from: start, to: point, in: imageSize)
            } else {
                end = point
            }
            mark.points = point == start ? [start] : [start, end]
        }
        live = mark
    }

    @discardableResult
    mutating func updateShiftConstraint(in imageSize: CGSize?) -> Bool {
        guard let mark = live, mark.kind.shiftConstraint != nil, let lastDragPoint else { return false }
        drag(to: lastDragPoint, constrainedIn: imageSize)
        return live != mark
    }

    mutating func end(at point: CGPoint, constrainedIn imageSize: CGSize? = nil,
                      mosaicSource: ShotMosaicSource? = nil, mosaicClip: CGRect? = nil) {
        drag(to: point, constrainedIn: imageSize)
        defer { cancel() }
        guard var mark = live, mark.points.count > 1 else { return }
        if mark.kind == .mosaic {
            guard let patch = mosaicSource?.render(mark, clippedTo: mosaicClip) else { return }
            mark.points.removeAll()
            mark.mosaic = patch
        }
        annotations.append(mark)
        redoStack.removeAll()
    }

    mutating func cancel() {
        live = nil
        lastDragPoint = nil
    }

    mutating func undo() {
        if let mark = annotations.popLast() { redoStack.append(mark) }
    }

    mutating func redo() {
        if let mark = redoStack.popLast() { annotations.append(mark) }
    }

    func rebased(to crop: CGRect) -> Self {
        Self(annotations: annotations.map { $0.rebased(to: crop) },
             redoStack: redoStack.map { $0.rebased(to: crop) })
    }

    func remappingMosaics(from source: CGRect, to destination: CGRect) -> Self {
        guard source != destination else { return self }
        let scaleX = destination.width / source.width
        let scaleY = destination.height / source.height
        func remap(_ mark: Annotation) -> Annotation {
            guard let patch = mark.mosaic else { return mark }
            let rect = CGRect(x: destination.minX + (patch.rect.minX - source.minX) * scaleX,
                              y: destination.minY + (patch.rect.minY - source.minY) * scaleY,
                              width: patch.rect.width * scaleX, height: patch.rect.height * scaleY)
            var mark = mark
            mark.mosaic = ShotMosaic(rect: rect, image: patch.image)
            return mark
        }
        return Self(annotations: annotations.map(remap), redoStack: redoStack.map(remap))
    }
}
