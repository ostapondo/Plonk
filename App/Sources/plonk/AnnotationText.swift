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

    func textBounds(in size: CGSize) -> CGRect {
        guard let text, let textStyle else { return .zero }
        let layout = ShotTextLayout(text.content, style: textStyle)
        let measured = ShotTextLayout.editingSize(for: layout.size, fontSize: text.fontSize)
        let scale = size.width * text.pointFraction
        return CGRect(origin: textOrigin(in: size),
                      size: CGSize(width: measured.width * scale, height: measured.height * scale))
    }

    func drawText(in context: GraphicsContext, size: CGSize) {
        guard let text, let textStyle else { return }
        let layout = ShotTextLayout(text.content, style: textStyle)
        let origin = textOrigin(in: size)
        let scale = size.width * text.pointFraction
        context.withCGContext { cg in
            cg.saveGState()
            cg.translateBy(x: origin.x, y: origin.y)
            cg.scaleBy(x: scale, y: scale)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: true)
            layout.draw()
            NSGraphicsContext.restoreGraphicsState()
            cg.restoreGState()
        }
    }
}
