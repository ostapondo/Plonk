import SwiftUI

struct AnnotationLayer: View {
    let annotations: [Annotation]
    var live: Annotation?
    var clip: CGRect?
    var pixelViewport: CGRect?
    var mosaicSource: ShotMosaicSource?
    var mosaicClip: CGRect?

    var body: some View {
        Canvas { context, size in
            var context = context
            if let clip { context.clip(to: Path(clip)) }
            AnnotationRenderer.draw(annotations, in: &context, size: size, pixelViewport: pixelViewport)
            if var draft = live {
                if draft.kind == .mosaic {
                    draft.mosaic = mosaicSource?.render(draft, clippedTo: mosaicClip)
                }
                AnnotationRenderer.draw([draft], in: &context, size: size, pixelViewport: pixelViewport)
            }
        }
    }
}
