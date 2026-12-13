import CoreGraphics
import Foundation

struct AnnotationHistory {
    private(set) var annotations: [Annotation] = []
    private var undoStack: [Change] = []
    private var redoStack: [Change] = []
    private(set) var live: Annotation?
    private var lastDragPoint: CGPoint?
    private var editableHighlight: UUID?

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    var nextStepNumber: Int { (annotations.compactMap { $0.step?.number }.max() ?? 0) + 1 }

    @discardableResult
    mutating func placeStep(at point: CGPoint, color: AnnotationColor, captureWidth: CGFloat,
                            diameter: Int = AnnotationStep.defaultDiameter) -> Annotation {
        let step = AnnotationStep(number: nextStepNumber, pointFraction: captureWidth > 0 ? 1 / captureWidth : 1,
                                  diameter: diameter)
        let mark = Annotation(kind: .stepNumber, points: [point], colorIndex: color.index, width: 0, step: step)
        commitMark(mark)
        return mark
    }

    mutating func commitMark(_ mark: Annotation) {
        let index = annotations.firstIndex { $0.id == mark.id } ?? annotations.count
        let previous = index < annotations.count ? annotations[index] : nil
        record(Change(index: index, before: previous, after: mark))
    }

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
        record(Change(index: annotations.count, before: nil, after: mark))
        if mark.kind == .regionHighlight { editableHighlight = mark.id }
    }

    mutating func cancel() {
        live = nil
        lastDragPoint = nil
    }

    @discardableResult
    mutating func commitText(_ mark: Annotation) -> UUID? {
        guard mark.draftContent != nil else { return nil }
        guard let updated = mark.committedDraft else {
            deleteMark(id: mark.id)
            return nil
        }
        commitMark(updated)
        return updated.id
    }

    mutating func deleteMark(id: UUID) {
        guard let index = annotations.firstIndex(where: { $0.id == id }) else { return }
        record(Change(index: index, before: annotations[index], after: nil))
    }

    func text(at point: CGPoint, in image: CGRect, clippedTo clip: CGRect) -> Annotation? {
        guard clip.contains(point) else { return nil }
        return annotations.reversed().first { mark in
            mark.kind == .text && mark.textBounds(in: image).contains(point)
        }
    }

    private mutating func record(_ change: Change) {
        guard change.before != change.after else { return }
        apply(change.after, replacing: change.before, at: change.index)
        undoStack.append(change)
        redoStack.removeAll()
    }

    mutating func undo() {
        guard var change = undoStack.popLast() else { return }
        if change.after != nil {
            // A region highlight's style is edited in place, so redo restores what is shown now.
            change.after = annotations[change.index]
            if change.after?.id == editableHighlight { finishHighlightStyleEditing() }
        }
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
             undoStack: undoStack.map { $0.mapping { $0.rebased(to: crop) } },
             redoStack: redoStack.map { $0.mapping { $0.rebased(to: crop) } },
             editableHighlight: editableHighlight)
    }

    private struct Change {
        let index: Int
        let before: Annotation?
        var after: Annotation?

        func mapping(_ transform: (Annotation) -> Annotation) -> Self {
            Self(index: index, before: before.map(transform), after: after.map(transform))
        }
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
        return Self(annotations: annotations.map(remap), undoStack: undoStack.map { $0.mapping(remap) },
                    redoStack: redoStack.map { $0.mapping(remap) }, editableHighlight: editableHighlight)
    }
}
