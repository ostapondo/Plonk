import SwiftUI

struct AnnotationLayer: View {
    let image: Image
    let annotations: [Annotation]
    var live: Annotation?
    var clip: CGRect?
    var pixelViewport: CGRect?
    var mosaicSource: ShotMosaicSource?
    var mosaicClip: CGRect?
    var captureHighlight: ShotCaptureHighlight?

    var body: some View {
        Canvas { context, size in
            let bounds = CGRect(origin: .zero, size: size)
            context.draw(image, in: bounds)
            let drawingArea = clip ?? bounds
            var drawing = context
            drawing.clip(to: Path(drawingArea))
            var marks = annotations
            if var draft = live {
                if draft.kind == .mosaic {
                    draft.mosaic = mosaicSource?.render(draft, clippedTo: mosaicClip)
                }
                marks.append(draft)
            }
            AnnotationRenderer.draw(marks, on: .mosaic, in: drawing, size: size, pixelViewport: pixelViewport)
            captureHighlight?.drawShade(in: context, bounds: bounds)
            let regions = marks.filter { $0.kind == .regionHighlight }
                .map { $0.boundingRect(in: size).intersection(drawingArea) }
                .filter { !$0.isEmpty }
            if !regions.isEmpty {
                ShotHighlightMask.draw(in: drawing, bounds: drawingArea, keepingBright: regions)
            }
            captureHighlight?.drawOutline(in: context)
            AnnotationRenderer.draw(marks, on: .drawing, in: drawing, size: size, pixelViewport: pixelViewport)
        }
    }
}
