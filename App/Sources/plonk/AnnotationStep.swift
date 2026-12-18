import SwiftUI

struct AnnotationStep: Equatable {
    static let defaultDiameter = 23

    let number: Int
    var pointFraction: CGFloat
    var diameter = Self.defaultDiameter
    var note = ""
}

extension Annotation {
    var draftContent: String? {
        get { text?.content ?? step?.note }
        set {
            guard let newValue else { return }
            text?.content = newValue
            step?.note = newValue
        }
    }

    var committedDraft: Annotation? {
        if text?.hasVisibleContent == true { return self }
        guard let step else { return nil }
        var mark = self
        if !step.note.hasVisibleAnnotationContent { mark.step?.note = "" }
        return mark
    }

    func stepBadge(in image: CGRect) -> StepBadge? {
        guard let step, let point = points.first else { return nil }
        return StepBadge(number: step.number, color: AnnotationColor.allCases[colorIndex],
                         center: CGPoint(x: image.minX + point.x * image.width, y: image.minY + point.y * image.height),
                         scale: image.width * step.pointFraction * (CGFloat(step.diameter) / StepBadge.diameter))
    }

    func drawStep(in context: GraphicsContext, size: CGSize) {
        stepBadge(in: CGRect(origin: .zero, size: size))?.draw(in: context)
    }
}
