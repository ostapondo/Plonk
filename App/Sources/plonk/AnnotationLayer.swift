import SwiftUI

struct AnnotationLayer: View {
    let image: Image
    let annotations: [Annotation]
    var live: Annotation?
    var clip: CGRect?
    var pixelViewport: CGRect?
    var mosaicSource: ShotMosaicSource?
    var mosaicClip: CGRect?
    var onMosaicsRendered: ((Bool) -> Void)?

    var body: some View {
        Canvas { context, size in
            context.draw(image, in: CGRect(origin: .zero, size: size))
            var context = context
            context.clip(to: Path(clip ?? CGRect(origin: .zero, size: size)))
            let mosaicsRendered = drawMosaics(in: context, size: size)
            onMosaicsRendered?(mosaicsRendered)
            for annotation in annotations where annotation.kind != .mosaic {
                AnnotationRenderer.draw(annotation, in: context, size: size)
            }
            if let live, live.kind != .mosaic {
                AnnotationRenderer.draw(live, in: context, size: size)
            }
        }
    }

    private func drawMosaics(in context: GraphicsContext, size: CGSize) -> Bool {
        var rendered = true
        for annotation in annotations where annotation.kind == .mosaic {
            guard let mosaic = annotation.mosaic, drawMosaic(mosaic, in: context, size: size) else {
                rendered = false
                continue
            }
        }
        if let live, var draft = live.mosaic, let rect = mosaicSource?.rect(for: live, clippedTo: mosaicClip) {
            draft.rect = rect
            _ = drawMosaic(draft, in: context, size: size)
        }
        return rendered
    }

    private func drawMosaic(_ mosaic: ShotMosaic, in context: GraphicsContext, size: CGSize) -> Bool {
        guard let rect = mosaic.rect, let viewport = pixelViewport else { return false }
        let pixels = rect.intersection(viewport).intersection(mosaicClip ?? viewport)
        guard !pixels.isEmpty else { return true }
        guard let image = mosaicSource?.render(rect: pixels, blockSize: mosaic.blockSize) else { return false }
        let origin = ImageFit.unitPoint(pixels.origin, in: viewport)
        let frame = CGRect(x: origin.x * size.width, y: origin.y * size.height,
                           width: pixels.width / viewport.width * size.width,
                           height: pixels.height / viewport.height * size.height)
        // A transparent sample replaces the base and earlier mosaics inside the patch.
        var patchContext = context
        patchContext.blendMode = .copy
        patchContext.draw(Image(decorative: image, scale: 1).interpolation(.none), in: frame)
        return true
    }
}
