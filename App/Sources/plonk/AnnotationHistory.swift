import CoreGraphics
import Foundation

struct AnnotationHistory {
    private(set) var annotations: [Annotation] = []
    private var undoStack: [Change] = []
    private var redoStack: [Change] = []
    private(set) var live: Annotation?
    private var lastDragPoint: CGPoint?

    var canUndo: Bool { !undoStack.isEmpty }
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
        record(Change(index: annotations.count, before: nil, after: mark))
    }

    mutating func cancel() {
        live = nil
        lastDragPoint = nil
    }

    @discardableResult
    mutating func commitText(_ mark: Annotation) -> UUID? {
        guard let text = mark.text else { return nil }
        let index = annotations.firstIndex { $0.id == mark.id } ?? annotations.count
        let previous = index < annotations.count ? annotations[index] : nil
        guard text.hasVisibleContent else { return previous?.id }
        record(Change(index: index, before: previous, after: mark))
        return mark.id
    }

    mutating func deleteText(id: UUID) {
        guard let index = annotations.firstIndex(where: { $0.id == id && $0.kind == .text }) else { return }
        record(Change(index: index, before: annotations[index], after: nil))
    }

    func text(at point: CGPoint, in image: CGRect, clippedTo clip: CGRect) -> Annotation? {
        guard clip.contains(point) else { return nil }
        return annotations.reversed().first { mark in
            mark.kind == .text && mark.textBounds(in: image.size)
                .offsetBy(dx: image.minX, dy: image.minY).contains(point)
        }
    }

    private mutating func record(_ change: Change) {
        guard change.before != change.after else { return }
        apply(change.after, replacing: change.before, at: change.index)
        undoStack.append(change)
        redoStack.removeAll()
    }

    mutating func undo() {
        guard let change = undoStack.popLast() else { return }
        apply(change.before, replacing: change.after, at: change.index)
        redoStack.append(change)
    }

    mutating func redo() {
        guard let change = redoStack.popLast() else { return }
        apply(change.after, replacing: change.before, at: change.index)
        undoStack.append(change)
    }

    private mutating func apply(_ mark: Annotation?, replacing previous: Annotation?, at index: Int) {
        if previous != nil { annotations.remove(at: index) }
        if let mark { annotations.insert(mark, at: index) }
    }

    func rebased(to crop: CGRect) -> Self {
        Self(annotations: annotations.map { $0.rebased(to: crop) },
             undoStack: undoStack.map { $0.rebased(to: crop) },
             redoStack: redoStack.map { $0.rebased(to: crop) })
    }

    private struct Change {
        let index: Int
        let before: Annotation?
        let after: Annotation?

        func rebased(to crop: CGRect) -> Self {
            Self(index: index, before: before?.rebased(to: crop), after: after?.rebased(to: crop))
        }
    }
}
