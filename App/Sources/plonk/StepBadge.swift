import CoreText
import SwiftUI

struct StepBadge {
    static let diameter = CGFloat(AnnotationStep.defaultDiameter)
    private static let typeSize: CGFloat = 12
    let number: Int
    let color: AnnotationColor
    let center: CGPoint
    let scale: CGFloat

    static func badgeWidth(for number: Int) -> CGFloat {
        let font = NSFont.monospacedDigitSystemFont(ofSize: typeSize, weight: .medium)
        let digits = String(number)
        let size = (digits as NSString).size(withAttributes: [.font: font])
        let twoDigits = ("99" as NSString).size(withAttributes: [.font: font])
        return diameter + ceil(max(0, size.width - twoDigits.width))
    }

    var bounds: CGRect {
        let width = Self.badgeWidth(for: number) * scale
        let height = Self.diameter * scale
        return CGRect(x: center.x - width / 2, y: center.y - height / 2, width: width, height: height)
    }

    var path: Path { outline(outset: 0) }

    func intersects(_ rect: CGRect) -> Bool {
        let radius = bounds.height / 2
        let dx = max(0, bounds.minX + radius - rect.maxX, rect.minX - (bounds.maxX - radius))
        let dy = max(0, center.y - rect.maxY, rect.minY - center.y)
        return !rect.isEmpty && hypot(dx, dy) < radius
    }

    func draw(in context: GraphicsContext) {
        context.fill(path, with: .color(Self.paint(color)))
        drawNumber(in: context, ink: color == .white ? .black : .white)
    }

    func drawSelection(in context: GraphicsContext) {
        let whiteEdge = outline(outset: 1.5)
        let ringStyle = FillStyle(eoFill: true, antialiased: true)
        var rim = outline(outset: 2.25)
        rim.addPath(whiteEdge)
        context.fill(rim, with: .color(.black.opacity(0.4)), style: ringStyle)

        var ring = whiteEdge
        ring.addPath(path)
        context.fill(ring, with: .color(.white), style: ringStyle)
    }

    private func outline(outset: CGFloat) -> Path {
        let frame = bounds.insetBy(dx: -outset, dy: -outset)
        return Path(roundedRect: frame, cornerRadius: frame.height / 2)
    }

    func drawNumber(in context: GraphicsContext, ink: Color) {
        let font = NSFont.monospacedDigitSystemFont(ofSize: Self.typeSize * scale, weight: .medium)
        let label = NSAttributedString(string: String(number), attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): NSColor(ink).cgColor,
        ])
        let line = CTLineCreateWithAttributedString(label as CFAttributedString)
        let glyphBounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        context.withCGContext { cg in
            cg.saveGState()
            // Core Text measures from the baseline in a y-up coordinate space.
            cg.translateBy(x: center.x - glyphBounds.midX, y: center.y + glyphBounds.midY)
            cg.scaleBy(x: 1, y: -1)
            cg.textMatrix = .identity
            cg.textPosition = .zero
            CTLineDraw(line, cg)
            cg.restoreGState()
        }
    }

    static func paint(_ color: AnnotationColor) -> Color {
        switch color {
        case .red: Color(red: 255 / 255, green: 74 / 255, blue: 77 / 255)
        case .orange: Color(red: 255 / 255, green: 147 / 255, blue: 73 / 255)
        case .yellow: Color(red: 255 / 255, green: 214 / 255, blue: 75 / 255)
        case .green: Color(red: 29 / 255, green: 207 / 255, blue: 105 / 255)
        case .blue: Color(red: 0, green: 142 / 255, blue: 247 / 255)
        case .purple: Color(red: 221 / 255, green: 58 / 255, blue: 232 / 255)
        case .black, .white: color.paint
        }
    }
}
