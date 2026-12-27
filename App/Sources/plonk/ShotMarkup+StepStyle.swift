import SwiftUI

extension ShotMarkup {
    func stepColor(_ session: ShotAnnotationState) -> Binding<AnnotationColor> {
        Binding(
            get: {
                guard let mark = self.activeStep else { return session.stepColor }
                return AnnotationColor.allCases[mark.colorIndex]
            },
            set: { color in
                self.finishText()
                session.stepColor = color
                self.updateStepStyle { $0.colorIndex = color.index }
            })
    }

    func stepDiameter(_ session: ShotAnnotationState) -> Binding<Int> {
        Binding(
            get: {
                self.activeStep?.step?.diameter ?? session.stepDiameter
            },
            set: { value in
                let diameter = value.clamped(to: AnnotationSize.stepDiameter.range)
                session.stepDiameter = diameter
                self.updateStepStyle { $0.step?.diameter = diameter }
            })
    }
}
