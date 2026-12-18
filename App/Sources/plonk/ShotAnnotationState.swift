import Combine
import CoreGraphics

final class ShotAnnotationState: ObservableObject {
    @Published var tool: Annotation.Kind?
    @Published var styles: AnnotationStyles
    @Published var stepColor: AnnotationColor
    @Published var stepDiameter: Int

    init(defaults: AnnotationStyles) {
        styles = defaults
        stepColor = defaults.stepNumber.color
        stepDiameter = defaults.stepNumber.width
    }

    func enterEditor() {
        if tool == nil { tool = .arrow }
    }

    @discardableResult
    func beginMark(in history: inout AnnotationHistory, at point: CGPoint, viewWidth: CGFloat,
                   pixelWidth: CGFloat? = nil) -> Bool {
        guard let tool, tool != .text, tool != .stepNumber else { return false }
        if let path = AnnotationStyles.path(for: tool) {
            let referenceWidth = tool == .regionHighlight ? pixelWidth ?? viewWidth : viewWidth
            history.begin(tool, at: point, style: styles[keyPath: path], referenceWidth: referenceWidth)
        } else {
            history.beginMosaic(at: point, blockSize: styles.mosaicBlockSize)
        }
        return true
    }
}
