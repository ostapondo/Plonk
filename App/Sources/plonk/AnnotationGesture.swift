import CoreGraphics

struct AnnotationGesture {
    enum Mode {
        case mark
        case placeStep(color: AnnotationColor, diameter: Int, onlyOnClick: Bool)
    }

    let start: CGPoint
    let viewport: AnnotationViewport
    let session: ShotAnnotationState
    let captureWidth: CGFloat
    let mode: Mode
    private(set) var moved = false

    func nearStart(_ point: CGPoint) -> Bool {
        hypot(point.x - start.x, point.y - start.y) < 1
    }

    mutating func drag(to point: CGPoint, shift: Bool, in interaction: inout AnnotationInteraction) {
        guard let kind = interaction.live?.kind else { return }
        moved = moved || !nearStart(point)
        guard moved || interaction.dragTarget != nil || kind == .mosaic || kind.drawsLineSegment else { return }
        let position = kind == .stepNumber && nearStart(point) ? start : point
        interaction.drag(to: viewport.unitPoint(position), constrainedIn: shift ? viewport.pixelViewport.size : nil)
    }
}
