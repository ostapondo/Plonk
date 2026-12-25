enum AnnotationPress {
    case edit(AnnotationHitTest.Hit, placeStepOnClick: Bool)
    case editNote(Annotation)
    case placeStep
    case text
    case draw
    case unhandled

    init(hit: AnnotationHitTest.Hit?, tool: Annotation.Kind?, clicks: Int, allowsDrawing: Bool) {
        let placing = tool == .stepNumber && allowsDrawing
        switch hit {
        case .body(let mark) where mark.kind == .stepNumber && clicks >= 2:
            self = .editNote(mark)
        case .body(let mark) where mark.kind == .text && placing:
            self = .text
        case .some(let hit):
            if case .body = hit, placing, hit.mark.kind != .stepNumber {
                self = .edit(hit, placeStepOnClick: true)
            } else {
                self = .edit(hit, placeStepOnClick: false)
            }
        case nil where placing:
            self = .placeStep
        case nil where tool == .text && allowsDrawing:
            self = .text
        case nil:
            self = allowsDrawing && tool != nil ? .draw : .unhandled
        }
    }
}
