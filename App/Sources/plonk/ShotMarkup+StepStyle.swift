import SwiftUI

extension ShotMarkup {
    func stepColor(_ session: ShotAnnotationState) -> Binding<AnnotationColor> {
        Binding(get: {
            guard let mark = self.activeMark, mark.step != nil else { return session.stepColor }
            return AnnotationColor.allCases[mark.colorIndex]
        }, set: { color in
            self.finishText()
            session.stepColor = color
            if self.activeMark?.step != nil { self.applyStyle { $0.colorIndex = color.index } }
        })
    }

    func stepDiameter(_ session: ShotAnnotationState) -> Binding<Int> {
        Binding(get: {
            self.activeMark?.step?.diameter ?? session.stepDiameter
        }, set: { value in
            let diameter = value.clamped(to: AnnotationSize.stepDiameter.range)
            session.stepDiameter = diameter
            if self.activeMark?.step != nil { self.applyStyle { $0.step?.diameter = diameter } }
        })
    }
}
