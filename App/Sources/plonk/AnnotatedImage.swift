import SwiftUI

struct AnnotatedImage: View {
    let image: NSImage
    let preview: AnnotationPreview
    var selectedMark: UUID?
    var selection: ShapeControls.Selection?
    var pixelViewport: CGRect?
    var mosaicSource: ShotMosaicSource?

    var body: some View {
        let size = pixelViewport?.size ?? image.size
        let aspectRatio = size.width > 0 && size.height > 0 ? size.width / size.height : nil
        AnnotationLayer(image: Image(nsImage: image), preview: preview,
                        selectedMark: selectedMark, selection: selection,
                        pixelViewport: pixelViewport, mosaicSource: mosaicSource)
            .aspectRatio(aspectRatio, contentMode: .fit)
            .clipped()
    }
}
