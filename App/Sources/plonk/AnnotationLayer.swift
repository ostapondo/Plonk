import SwiftUI

struct AnnotationLayer: View {
    let image: Image?
    let annotations: [Annotation]
    var live: Annotation?
    var selectedMark: UUID?
    var selection: ShapeControls.Selection?
    var clip: CGRect?
    var pixelViewport: CGRect?
    var mosaicSource: ShotMosaicSource?
    var mosaicClip: CGRect?
    var selectionOverlay: ((GraphicsContext, CGRect) -> Void)?

    var body: some View {
        Canvas { context, size in
            let bounds = CGRect(origin: .zero, size: size)
            if let image { context.draw(image, in: bounds) }
            let drawingArea = clip ?? bounds
            var drawing = context
            drawing.clip(to: Path(drawingArea))
            let marks = previewAnnotations
            AnnotationRenderer.draw(marks, on: .mosaic, in: drawing, size: size, pixelViewport: pixelViewport)
            ShotHighlightMask.drawRegions(from: marks, in: drawing, canvasSize: size, clippedTo: drawingArea)
            selectionOverlay?(context, bounds)
            AnnotationRenderer.draw(marks, on: .drawing, in: drawing, size: size, pixelViewport: pixelViewport)
            if let selection, let mark = marks.first(where: { $0.id == selection.id }) {
                ShapeControls(mark, size: size, viewport: pixelViewport ?? bounds).draw(in: drawing, color: selection.color)
            }
            if let mark = marks.first(where: { $0.id == selectedMark }) {
                if let badge = mark.stepBadge(in: bounds) {
                    badge.drawSelection(in: drawing)
                } else if mark.kind == .text {
                    let outline = mark.textBounds(in: bounds)
                    let style = ShotTextLayout.outlineStyle
                    let inset = style.lineWidth / 2
                    drawing.stroke(Path(outline.insetBy(dx: inset, dy: inset)), with: .color(mark.color), style: style)
                }
            }
        }
    }

    private var previewAnnotations: [Annotation] {
        guard var draft = live else { return annotations }
        if draft.kind == .mosaic, !draft.points.isEmpty {
            draft.mosaic = mosaicSource?.render(draft, clippedTo: mosaicClip)
        }
        if let index = annotations.firstIndex(where: { $0.id == draft.id }) {
            var marks = annotations
            marks[index] = draft
            return marks
        }
        return annotations + [draft]
    }
}
