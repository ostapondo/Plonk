import SwiftUI

struct QuickShotBackdrop: Equatable {
    static let accent = NSColor(srgbRed: 0, green: 119 / 255, blue: 246 / 255, alpha: 1)
    let selection: CGRect?
    var hover: CGRect?
    var selected: [CGRect] = []
    var extending = false
    var handles = true

    func draw(in context: GraphicsContext, bounds: CGRect) {
        if let selection {
            ShotHighlightMask.draw(in: context, bounds: bounds, keepingBright: [selection])
            drawOutline(in: context)
            return
        }
        let hover = hover.flatMap { selected.contains($0) ? nil : $0 }
        ShotHighlightMask.draw(in: context, bounds: bounds, keepingBright: selected + (hover.map { [$0] } ?? []))
        let color = GraphicsContext.Shading.color(Color(nsColor: Self.accent))
        for frame in selected { context.stroke(Path(frame), with: color, lineWidth: 2) }
        if let hover {
            context.stroke(Path(hover), with: color, style: StrokeStyle(lineWidth: 2, dash: extending ? [5, 4] : []))
        }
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
