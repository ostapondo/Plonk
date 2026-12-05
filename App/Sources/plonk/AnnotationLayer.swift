import SwiftUI

struct AnnotationLayer: View {
    let image: Image
    let annotations: [Annotation]
    var live: Annotation?
    var selectedText: UUID?
    var clip: CGRect?
    var pixelViewport: CGRect?
    var mosaicSource: ShotMosaicSource?
    var mosaicClip: CGRect?

    var body: some View {
        Canvas { context, size in
            context.draw(image, in: CGRect(origin: .zero, size: size))
            var context = context
            context.clip(to: Path(clip ?? CGRect(origin: .zero, size: size)))
            var marks = annotations
            if var draft = live {
                if draft.kind == .mosaic {
                    draft.mosaic = mosaicSource?.render(draft, clippedTo: mosaicClip)
                }
                marks.append(draft)
            }
            for layer in Annotation.RenderLayer.allCases {
                AnnotationRenderer.draw(marks, on: layer, in: context, size: size, pixelViewport: pixelViewport)
            }
            if let mark = annotations.first(where: { $0.id == selectedText }) {
                let bounds = mark.textBounds(in: CGRect(origin: .zero, size: size))
                let style = ShotTextLayout.outlineStyle
                let inset = style.lineWidth / 2
                context.stroke(Path(bounds.insetBy(dx: inset, dy: inset)), with: .color(mark.color), style: style)
            }
        }
    }
}
