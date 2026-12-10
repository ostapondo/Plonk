import CoreGraphics
import Foundation

struct AnnotationHistory {
    private(set) var annotations: [Annotation] = []
    private var redoStack: [Annotation] = []
    private(set) var live: Annotation?
    private var lastDragPoint: CGPoint?
    private var editableHighlight: UUID?

    var canUndo: Bool { !annotations.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    /// The reference width uses the same unit as the style, whether view points or source pixels.
    mutating func begin(_ kind: Annotation.Kind, at point: CGPoint, style: AnnotationStyle, referenceWidth: CGFloat) {
        begin(kind, at: point, color: style.color.index, width: Double(style.width) / max(referenceWidth, 1))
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
        if mark.kind == .rectangle || mark.kind == .regionHighlight {
            guard !mark.boundingRect(in: CGSize(width: 1, height: 1)).isEmpty else { return }
        }
        if mark.kind == .mosaic {
            guard let patch = mosaicSource?.render(mark, clippedTo: mosaicClip) else { return }
            mark.points.removeAll()
            mark.mosaic = patch
        }
        annotations.append(mark)
        if mark.kind == .regionHighlight { editableHighlight = mark.id }
        redoStack.removeAll()
    }

    mutating func cancel() {
        live = nil
        lastDragPoint = nil
    }

    mutating func undo() {
        guard let mark = annotations.popLast() else { return }
        if mark.id == editableHighlight { finishHighlightStyleEditing() }
        redoStack.append(mark)
    }

    mutating func redo() {
        if let mark = redoStack.popLast() { annotations.append(mark) }
    }

    mutating func finishHighlightStyleEditing() {
        editableHighlight = nil
    }

    mutating func applyRegionHighlightStyle(_ style: AnnotationStyle, pixelWidth: CGFloat) {
        guard let editableHighlight, let index = annotations.lastIndex(where: { $0.id == editableHighlight }) else {
            return
        }
        annotations[index].colorIndex = style.color.index
        annotations[index].width = Double(style.width) / max(pixelWidth, 1)
    }

    func rebased(to crop: CGRect) -> Self {
        Self(annotations: annotations.map { $0.rebased(to: crop) },
             redoStack: redoStack.map { $0.rebased(to: crop) },
             editableHighlight: editableHighlight)
    }
}
