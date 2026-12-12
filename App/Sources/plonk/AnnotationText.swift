import SwiftUI

struct AnnotationText: Equatable {
    var content: String
    var fontSize: Int
    /// One typographic point as a fraction of the captured image's width.
    var pointFraction: CGFloat

    var hasVisibleContent: Bool {
        content.unicodeScalars.contains { scalar in
            !scalar.properties.isWhitespace && !scalar.properties.isDefaultIgnorableCodePoint &&
                !CharacterSet.controlCharacters.contains(scalar)
        }
    }
}

extension Annotation {
    static func text(at point: CGPoint, content: String = "", style: AnnotationStyle, captureWidth: CGFloat) -> Self {
        Annotation(kind: .text, points: [point], colorIndex: style.color.index, width: 0,
                   text: AnnotationText(content: content, fontSize: style.width, pointFraction: 1 / max(1, captureWidth)))
    }

    var textStyle: AnnotationStyle? {
        get {
            text.map { AnnotationStyle(width: $0.fontSize, color: AnnotationColor.allCases[colorIndex]) }
        }
        set {
            guard let newValue, text != nil else { return }
            text?.fontSize = newValue.width
            colorIndex = newValue.color.index
        }
    }

    func textOrigin(in size: CGSize) -> CGPoint {
        let anchor = points.first ?? .zero
        return CGPoint(x: anchor.x * size.width, y: anchor.y * size.height)
    }

    func textPlacement(in image: CGRect) -> ShotTextLayout.Placement? {
        guard let text else { return nil }
        let anchor = textOrigin(in: image.size)
        return ShotTextLayout.Placement(origin: CGPoint(x: image.minX + anchor.x, y: image.minY + anchor.y),
                                        scale: image.width * text.pointFraction, fontSize: text.fontSize)
    }

    func textBounds(in image: CGRect) -> CGRect {
        guard let text, let textStyle, let placement = textPlacement(in: image) else { return .zero }
        let layout = ShotTextLayout(text.content, style: textStyle)
        return placement.frame(for: placement.editingBounds(for: layout.size))
    }

    func drawText(in context: GraphicsContext, size: CGSize) {
        guard let text, let textStyle,
              let placement = textPlacement(in: CGRect(origin: .zero, size: size)) else { return }
        let layout = ShotTextLayout(text.content, style: textStyle)
        context.withCGContext { cg in
            cg.saveGState()
            cg.translateBy(x: placement.origin.x, y: placement.origin.y)
            cg.scaleBy(x: placement.scale, y: placement.scale)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: true)
            layout.draw()
            NSGraphicsContext.restoreGraphicsState()
            cg.restoreGState()
        }
    }
}
