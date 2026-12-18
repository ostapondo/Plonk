import SwiftUI

struct QuickShotBackdrop {
    static let accent = NSColor(srgbRed: 0, green: 119 / 255, blue: 246 / 255, alpha: 1)
    let selection: CGRect?
    var handles = true

    func draw(in context: GraphicsContext, bounds: CGRect) {
        ShotHighlightMask.draw(in: context, bounds: bounds, keepingBright: selection.map { [$0] } ?? [])
        drawOutline(in: context)
    }

    private func drawOutline(in context: GraphicsContext) {
        guard let frame = selection else { return }
        let accent = GraphicsContext.Shading.color(Color(nsColor: Self.accent))
        context.stroke(Path(frame), with: accent, lineWidth: 1)

        guard handles else { return }
        let dx = min(ShotSelection.handleLength, frame.width / 2)
        let dy = min(ShotSelection.handleLength, frame.height / 2)
        let corners = Path { path in
            for (x, directionX) in [(frame.minX, 1.0), (frame.maxX, -1.0)] {
                for (y, directionY) in [(frame.minY, 1.0), (frame.maxY, -1.0)] {
                    path.move(to: CGPoint(x: x, y: y + dy * directionY))
                    path.addLine(to: CGPoint(x: x, y: y))
                    path.addLine(to: CGPoint(x: x + dx * directionX, y: y))
                }
            }
        }
        context.stroke(corners, with: accent, lineWidth: 4)
    }
}
