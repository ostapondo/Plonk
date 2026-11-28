import CoreGraphics

struct AnnotationHistory {
    private(set) var annotations: [Annotation] = []
    private var redoStack: [Annotation] = []
    private(set) var live: Annotation?

    var canUndo: Bool { !annotations.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    /// `viewWidth` is how wide the image is drawn on screen, in points: a width is what the
    /// stroke looks like while drawing, so 4 reads the same on a Retina and a standard display.
    mutating func begin(_ kind: Annotation.Kind, at point: CGPoint, style: AnnotationStyle, viewWidth: CGFloat) {
        begin(kind, at: point, color: style.color.index, width: Double(style.width) / Double(max(viewWidth, 1)))
    }

    mutating func begin(_ kind: Annotation.Kind, at point: CGPoint, color: Int, width: Double) {
        live = Annotation(kind: kind, points: [point], colorIndex: color, width: width)
    }

    mutating func beginMosaic(at point: CGPoint, blockSize: Int) {
        live = Annotation(kind: .mosaic, points: [point], colorIndex: 0, width: 0, mosaicBlockSize: blockSize)
    }

    mutating func drag(to point: CGPoint) {
        guard var mark = live, let start = mark.points.first, mark.points.last != point else { return }
        if mark.kind.tracksEveryPoint {
            mark.points.append(point)
        } else {
            mark.points = point == start ? [start] : [start, point]
        }
        live = mark
    }

    mutating func end(at point: CGPoint, mosaicSource: ShotMosaicSource? = nil, mosaicClip: CGRect? = nil) {
        drag(to: point)
        defer { live = nil }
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
}
