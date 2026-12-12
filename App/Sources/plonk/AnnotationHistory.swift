import CoreGraphics
import Foundation

struct AnnotationHistory {
    private(set) var annotations: [Annotation] = []
    private var undoStack: [Change] = []
    private var redoStack: [Change] = []
    private(set) var live: Annotation?
    private var lastDragPoint: CGPoint?
    private var editableHighlight: UUID?
    private(set) var selectedShape: UUID?
    private var edit: AnnotationEdit?

    var isEditingShape: Bool { edit != nil }

    mutating func beginEdit(at point: CGPoint, size: CGSize, viewport: CGRect) -> Bool {
        let start = ImageFit.unitPoint(point, in: CGRect(origin: .zero, size: size))
        if let selectedShape, let index = annotations.firstIndex(where: { $0.id == selectedShape }),
           let handle = ShapeControls(annotations[index], size: size, viewport: viewport).handle(at: point) {
            edit = AnnotationEdit(index: index, target: handle, start: start, viewport: viewport)
            return true
        }
        selectedShape = nil
        for layer in [Annotation.RenderLayer.drawing, .mosaic] {
            guard let index = annotations.lastIndex(where: {
                $0.kind.renderLayer == layer && ShapeControls.contains(point, in: $0, size: size, viewport: viewport)
            }) else { continue }
            let mark = annotations[index]
            guard mark.kind != .text else { return false }
            finishHighlightStyleEditing()
            selectedShape = mark.id
            edit = AnnotationEdit(index: index, target: .move, start: start, viewport: viewport)
            return true
        }
        return false
    }

    var canUndo: Bool { !undoStack.isEmpty }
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
        lastDragPoint = point
        if let edit {
            live = edit.preview(annotations[edit.index], to: point, shift: imageSize != nil)
            return
        }
        guard var mark = live, let start = mark.points.first else { return }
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
        guard let mark = live, edit != nil || mark.kind.shiftConstraint != nil, let lastDragPoint else { return false }
        drag(to: lastDragPoint, constrainedIn: imageSize)
        return live != mark
    }

    mutating func end(at point: CGPoint, constrainedIn imageSize: CGSize? = nil,
                      mosaicSource: ShotMosaicSource? = nil, mosaicClip: CGRect? = nil) {
        drag(to: point, constrainedIn: imageSize)
        defer { cancel() }
        guard var mark = live, mark.points.count > 1 else { return }
        if edit != nil, mark.kind.drawsLineSegment {
            let a = mark.points[0], b = mark.points[1]
            guard hypot(a.x - b.x, a.y - b.y) > 1e-12 else { return }
        }
        if mark.kind == .rectangle || mark.kind == .regionHighlight {
            guard !mark.boundingRect(in: CGSize(width: 1, height: 1)).isEmpty else { return }
        }
        if mark.kind == .mosaic {
            guard let patch = mosaicSource?.render(mark, clippedTo: mosaicClip) else { return }
            guard patch.rect != mark.mosaic?.rect else { return }
            mark.points.removeAll()
            mark.mosaic = patch
        }
        if let edit {
            record(Change(index: edit.index, before: annotations[edit.index], after: mark))
            return
        }
        record(Change(index: annotations.count, before: nil, after: mark))
        if mark.kind == .regionHighlight { editableHighlight = mark.id }
    }

    mutating func cancel() {
        edit = nil
        live = nil
        lastDragPoint = nil
    }

    @discardableResult
    mutating func commitText(_ mark: Annotation) -> UUID? {
        guard let text = mark.text else { return nil }
        let index = annotations.firstIndex { $0.id == mark.id } ?? annotations.count
        let previous = index < annotations.count ? annotations[index] : nil
        let updated = text.hasVisibleContent ? mark : nil
        record(Change(index: index, before: previous, after: updated))
        return updated?.id
    }

    mutating func deleteText(id: UUID) {
        guard let index = annotations.firstIndex(where: { $0.id == id && $0.kind == .text }) else { return }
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
        cancel()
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
        cancel()
        guard let change = redoStack.popLast() else { return }
        apply(change.after, replacing: change.before, at: change.index)
        undoStack.append(change)
    }

    private mutating func apply(_ mark: Annotation?, replacing previous: Annotation?, at index: Int) {
        if mark == nil, previous?.id == selectedShape { selectedShape = nil }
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
        func mapped(_ rect: CGRect) -> CGRect {
            CGRect(x: destination.minX + (rect.minX - source.minX) * scaleX,
                   y: destination.minY + (rect.minY - source.minY) * scaleY,
                   width: rect.width * scaleX, height: rect.height * scaleY)
        }
        func remap(_ mark: Annotation) -> Annotation {
            guard let patch = mark.mosaic else { return mark }
            var mark = mark
            mark.mosaic = ShotMosaic(rect: mapped(patch.rect), image: patch.image, sampledRect: mapped(patch.sampledRect))
            return mark
        }
        return Self(annotations: annotations.map(remap), undoStack: undoStack.map { $0.mapping(remap) },
                    redoStack: redoStack.map { $0.mapping(remap) }, editableHighlight: editableHighlight)
    }
}
