import Foundation

struct AnnotationInteraction {
    private enum Pending {
        case drawing(Annotation)
        case dragging(AnnotationTransaction, AnnotationEdit)
        case sizing(AnnotationTransaction)
    }

    private(set) var history: AnnotationHistory
    private(set) var selectedID: UUID?
    private var pending: Pending?
    private var lastDragPoint: CGPoint?

    init(history: AnnotationHistory = .init()) {
        self.history = history
    }

    var annotations: [Annotation] { history.annotations }
    var canUndo: Bool { history.canUndo }
    var canRedo: Bool { history.canRedo && !(sizeTransaction?.hasChanges ?? false) }

    var live: Annotation? {
        switch pending {
        case .drawing(let mark): mark
        case .dragging(let change, _): change.preview
        case .sizing, nil: nil
        }
    }

    var dragTarget: ShapeControls.Target? {
        if case .dragging(_, let edit) = pending { return edit.target }
        return nil
    }

    var sizeTransaction: AnnotationTransaction? {
        if case .sizing(let change) = pending { return change }
        return nil
    }

    var selectedMark: Annotation? {
        if let sizeTransaction { return sizeTransaction.preview }
        return selectedID.flatMap { history.annotation(id: $0) }
    }

    var hitTest: AnnotationHitTest { AnnotationHitTest(annotations: annotations, selected: selectedMark) }

    mutating func select(_ id: UUID?) {
        finishSizeEditing()
        selectedID = id
    }

    mutating func beginEdit(at point: CGPoint, size: CGSize, viewport: CGRect, allowsText: Bool = false,
                            drawing: Bool = false) -> Bool {
        finishSizeEditing()
        let hit = hitTest.hit(at: point, size: size, viewport: viewport, allowsText: allowsText, drawing: drawing)
        return beginEdit(hit, at: point, size: size, viewport: viewport)
    }

    mutating func beginEdit(_ hit: AnnotationHitTest.Hit?, at point: CGPoint, size: CGSize, viewport: CGRect) -> Bool {
        guard let hit else {
            selectedID = nil
            finishHighlightStyleEditing()
            return false
        }
        let start = ImageFit.unitPoint(point, in: CGRect(origin: .zero, size: size))
        if case .body = hit { history.finishAmending() }
        selectedID = hit.mark.id
        let edit = AnnotationEdit(target: hit.target, start: start, viewport: viewport)
        pending = .dragging(AnnotationTransaction(hit.mark), edit)
        lastDragPoint = nil
        return true
    }

    mutating func beginSizeEditing() {
        guard pending == nil, let selectedMark else { return }
        pending = .sizing(AnnotationTransaction(selectedMark))
    }

    mutating func finishSizeEditing() {
        guard let sizeTransaction else { return }
        pending = nil
        sizeTransaction.commit(to: &history)
    }

    mutating func updateSelected(_ mark: Annotation) {
        guard mark.id == selectedID, mark != selectedMark, live == nil else { return }
        if mark.id == history.amendableID { history.finishAmending() }
        if var change = sizeTransaction {
            change.preview = mark
            pending = .sizing(change)
        } else {
            history.replace(mark)
        }
    }

    mutating func begin(_ kind: Annotation.Kind, at point: CGPoint, style: AnnotationStyle, referenceWidth: CGFloat) {
        begin(kind, at: point, color: style.color.index, width: Double(style.width) / max(referenceWidth, 1))
    }

    mutating func begin(_ kind: Annotation.Kind, at point: CGPoint, color: Int, width: Double) {
        cancel()
        pending = .drawing(Annotation(kind: kind, points: [point], colorIndex: color, width: width))
    }

    mutating func beginMosaic(at point: CGPoint, blockSize: Int) {
        cancel()
        pending = .drawing(Annotation(kind: .mosaic, points: [point], colorIndex: 0, width: 0, mosaicBlockSize: blockSize))
    }

    mutating func drag(to point: CGPoint, constrainedIn imageSize: CGSize? = nil) {
        lastDragPoint = point
        if case .dragging(var change, let edit) = pending {
            change.preview = edit.preview(change.original, to: point, shift: imageSize != nil)
            pending = .dragging(change, edit)
            return
        }
        guard case .drawing(var mark) = pending, let start = mark.points.first else { return }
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
        pending = .drawing(mark)
    }

    @discardableResult
    mutating func updateShiftConstraint(in imageSize: CGSize?) -> Bool {
        guard let mark = live, dragTarget != nil || mark.kind.shiftConstraint != nil, let lastDragPoint else { return false }
        drag(to: lastDragPoint, constrainedIn: imageSize)
        return live != mark
    }

    mutating func end(at point: CGPoint, constrainedIn imageSize: CGSize? = nil,
                      mosaicSource: ShotMosaicSource? = nil, mosaicClip: CGRect? = nil) {
        drag(to: point, constrainedIn: imageSize)
        defer { cancel() }
        guard var mark = live, mark.points.count > 1 || mark.kind == .text else { return }
        if dragTarget != nil, mark.kind.drawsLineSegment {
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
        if case .dragging(var change, _) = pending {
            change.preview = mark
            change.commit(to: &history)
            return
        }
        history.append(mark, amendable: mark.kind == .regionHighlight)
        selectedID = mark.kind.hasShapeHandles ? mark.id : nil
    }

    mutating func cancel() {
        pending = nil
        lastDragPoint = nil
    }

    @discardableResult
    mutating func placeStep(at point: CGPoint, color: AnnotationColor, captureWidth: CGFloat,
                            diameter: Int = AnnotationStep.defaultDiameter) -> Annotation {
        history.placeStep(at: point, color: color, captureWidth: captureWidth, diameter: diameter)
    }

    @discardableResult
    mutating func commitText(_ mark: Annotation) -> UUID? {
        let id = history.commitText(mark)
        validateSelection()
        return id
    }

    mutating func remove(id: UUID) {
        cancel()
        history.remove(id: id)
        if selectedID == id { selectedID = nil }
    }

    mutating func undo() {
        finishSizeEditing()
        cancel()
        history.undo()
        validateSelection()
    }

    mutating func redo() {
        finishSizeEditing()
        cancel()
        history.redo()
        validateSelection()
    }

    private mutating func validateSelection() {
        if selectedMark == nil { selectedID = nil }
    }

    mutating func finishHighlightStyleEditing() {
        history.finishAmending()
    }

    mutating func applyRegionHighlightStyle(_ style: AnnotationStyle, pixelWidth: CGFloat) {
        guard let id = history.amendableID, var mark = history.annotation(id: id) else { return }
        mark.colorIndex = style.color.index
        mark.width = Double(style.width) / max(pixelWidth, 1)
        history.amend(mark)
    }
}
