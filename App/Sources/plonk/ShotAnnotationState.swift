import Combine
import CoreGraphics

final class ShotAnnotationState: ObservableObject {
    @Published var tool: Annotation.Kind?
    @Published var styles: AnnotationStyles

    init(defaults: AnnotationStyles) {
        styles = defaults
    }

    func enterEditor() {
        if tool == nil { tool = .arrow }
    }

    @discardableResult
    func beginMark(in history: inout AnnotationHistory, at point: CGPoint, viewWidth: CGFloat) -> Bool {
        guard let tool, tool != .text else { return false }
        if let path = AnnotationStyles.path(for: tool) {
            history.begin(tool, at: point, style: styles[keyPath: path], viewWidth: viewWidth)
        } else {
            history.beginMosaic(at: point, blockSize: styles.mosaicBlockSize)
        }
        return true
    }
}
