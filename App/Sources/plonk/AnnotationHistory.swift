import CoreGraphics
import Foundation

struct AnnotationHistory {
    private(set) var annotations: [Annotation] = []
    private var undoStack: [Change] = []
    private var redoStack: [Change] = []
    private(set) var amendableID: UUID?

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    var nextStepNumber: Int { (annotations.compactMap { $0.step?.number }.max() ?? 0) + 1 }

    @discardableResult
    mutating func placeStep(at point: CGPoint, color: AnnotationColor, captureWidth: CGFloat,
                            diameter: Int = AnnotationStep.defaultDiameter) -> Annotation {
        let step = AnnotationStep(number: nextStepNumber, pointFraction: captureWidth > 0 ? 1 / captureWidth : 1,
                                  diameter: diameter)
        let mark = Annotation(kind: .stepNumber, points: [point], colorIndex: color.index, width: 0, step: step)
        append(mark)
        return mark
    }

    func annotation(id: UUID) -> Annotation? {
        annotations.first { $0.id == id }
    }

    mutating func append(_ mark: Annotation, amendable: Bool = false) {
        record(Change(index: annotations.count, before: nil, after: mark))
        if amendable { amendableID = mark.id }
    }

    mutating func replace(_ mark: Annotation) {
        guard let index = annotations.firstIndex(where: { $0.id == mark.id }) else { return }
        record(Change(index: index, before: annotations[index], after: mark))
    }

    mutating func remove(id: UUID) {
        guard let index = annotations.firstIndex(where: { $0.id == id }) else { return }
        record(Change(index: index, before: annotations[index], after: nil))
    }

    @discardableResult
    mutating func commitText(_ mark: Annotation) -> UUID? {
        guard mark.draftContent != nil else { return nil }
        guard let updated = mark.committedDraft else {
            remove(id: mark.id)
            return nil
        }
        if annotation(id: mark.id) == nil { append(updated) }
        else { replace(updated) }
        return updated.id
    }

    mutating func finishAmending() {
        amendableID = nil
    }

    mutating func amend(_ mark: Annotation) {
        guard amendableID == mark.id, let index = annotations.firstIndex(where: { $0.id == mark.id }) else { return }
        annotations[index] = mark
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
            change.after = annotations[change.index]
            if change.after?.id == amendableID { finishAmending() }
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
        if mark == nil, previous?.id == amendableID { finishAmending() }
        switch (previous, mark) {
        case (.some, .some(let mark)): annotations[index] = mark
        case (.some, nil): annotations.remove(at: index)
        case (nil, .some(let mark)): annotations.insert(mark, at: index)
        case (nil, nil): break
        }
    }

    func rebased(to crop: CGRect) -> Self {
        mapping { $0.rebased(to: crop) }
    }

    private func mapping(_ transform: (Annotation) -> Annotation) -> Self {
        Self(annotations: annotations.map(transform),
             undoStack: undoStack.map { $0.mapping(transform) },
             redoStack: redoStack.map { $0.mapping(transform) },
             amendableID: amendableID)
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
        let viewport = AnnotationViewport(image: destination, pixels: source)
        return mapping { mark in
            guard let patch = mark.mosaic else { return mark }
            var mark = mark
            mark.mosaic = ShotMosaic(rect: viewport.viewRect(for: patch.rect), image: patch.image,
                                     sampledRect: viewport.viewRect(for: patch.sampledRect))
            return mark
        }
    }
}
