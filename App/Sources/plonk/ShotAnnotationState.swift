import Combine
import CoreGraphics

final class ShotAnnotationState: ObservableObject {
    @Published var tool: Annotation.Kind? {
        willSet { lastColor = controlColor(in: styles) }
    }
    private var lastColor = AnnotationColor.red
    @Published var styles: AnnotationStyles

    init(defaults: AnnotationStyles) {
        styles = defaults
    }

    private func controlColor(in styles: AnnotationStyles) -> AnnotationColor {
        guard let tool else { return lastColor }
        if tool == .text { return styles.text.color }
        guard let path = AnnotationStyles.path(for: tool) else { return lastColor }
        return styles[keyPath: path].color
    }

    func selection(for history: AnnotationHistory, styles: AnnotationStyles? = nil) -> ShapeControls.Selection? {
        guard let id = history.selectedShape else { return nil }
        return ShapeControls.Selection(id: id, color: controlColor(in: styles ?? self.styles).paint)
    }

    func enterEditor() {
        if tool == nil { tool = .arrow }
    }

    @discardableResult
    func beginMark(in history: inout AnnotationHistory, at point: CGPoint, viewWidth: CGFloat,
                   pixelWidth: CGFloat? = nil) -> Bool {
        guard let tool, tool != .text else { return false }
        if let path = AnnotationStyles.path(for: tool) {
            let referenceWidth = tool == .regionHighlight ? pixelWidth ?? viewWidth : viewWidth
            history.begin(tool, at: point, style: styles[keyPath: path], referenceWidth: referenceWidth)
        } else {
            history.beginMosaic(at: point, blockSize: styles.mosaicBlockSize)
        }
        return true
    }
}
