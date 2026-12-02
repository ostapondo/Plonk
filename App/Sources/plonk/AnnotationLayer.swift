import SwiftUI

struct AnnotationLayer: View {
    let image: Image
    let annotations: [Annotation]
    var live: Annotation?
    var clip: CGRect?
    var pixelViewport: CGRect?
    var mosaicSource: ShotMosaicSource?
    var mosaicClip: CGRect?
    var selectionOverlay: ((GraphicsContext, CGRect) -> Void)?

    var body: some View {
        Canvas { context, size in
            let bounds = CGRect(origin: .zero, size: size)
            context.draw(image, in: bounds)
            let drawingArea = clip ?? bounds
            var drawing = context
            drawing.clip(to: Path(drawingArea))
            let marks = previewAnnotations
            AnnotationRenderer.draw(marks, on: .mosaic, in: drawing, size: size, pixelViewport: pixelViewport)
            ShotHighlightMask.drawRegions(from: marks, in: drawing, canvasSize: size, clippedTo: drawingArea)
            selectionOverlay?(context, bounds)
            AnnotationRenderer.draw(marks, on: .drawing, in: drawing, size: size, pixelViewport: pixelViewport)
        }
    }

    private var previewAnnotations: [Annotation] {
        guard var draft = live else { return annotations }
        if draft.kind == .mosaic {
            draft.mosaic = mosaicSource?.render(draft, clippedTo: mosaicClip)
        }
        return annotations + [draft]
    }
}
