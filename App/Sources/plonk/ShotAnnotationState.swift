import Combine
import CoreGraphics

final class ShotAnnotationState: ObservableObject {
    @Published var tool: Annotation.Kind? {
        willSet { lastColor = controlColor }
    }
    private var lastColor = AnnotationColor.red
    @Published var styles: AnnotationStyles

    init(defaults: AnnotationStyles) {
        styles = defaults
    }

    private var controlColor: AnnotationColor {
        guard let tool else { return lastColor }
        if tool == .text { return styles.text.color }
        guard let path = AnnotationStyles.path(for: tool) else { return lastColor }
        return styles[keyPath: path].color
    }

    func styleKind(for interaction: AnnotationInteraction) -> Annotation.Kind? {
        interaction.selectedMark?.kind ?? tool
    }

    func selection(for interaction: AnnotationInteraction) -> ShapeControls.Selection? {
        guard let mark = interaction.selectedMark, mark.kind != .text else { return nil }
        return ShapeControls.Selection(id: mark.id, color: mark.kind == .mosaic ? controlColor.paint : mark.color)
    }

    func enterEditor() {
        if tool == nil { tool = .arrow }
    }

    @discardableResult
    func beginMark(in interaction: inout AnnotationInteraction, at point: CGPoint, viewWidth: CGFloat,
                   pixelWidth: CGFloat? = nil) -> Bool {
        guard let tool, tool != .text else { return false }
        if let path = AnnotationStyles.path(for: tool) {
            let referenceWidth = AnnotationViewport.referenceWidth(for: tool, viewWidth: viewWidth, pixelWidth: pixelWidth)
            interaction.begin(tool, at: point, style: styles[keyPath: path], referenceWidth: referenceWidth)
        } else {
            interaction.beginMosaic(at: point, blockSize: styles.mosaicBlockSize)
        }
        return true
    }
}
