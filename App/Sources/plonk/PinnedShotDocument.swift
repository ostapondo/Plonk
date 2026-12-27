import SwiftUI

struct PinnedShotDocument {
    let image: NSImage
    var history: AnnotationHistory
    let mosaicSource: ShotMosaicSource
    let annotation: ShotAnnotationState

    init(crop: ShotCrop, annotation: ShotAnnotationState) {
        image = crop.image
        history = crop.history
        mosaicSource = crop.mosaicSource
        self.annotation = annotation
    }

    init?(frame: CGImage, displaySize: CGSize, preserving previous: Self? = nil, defaults: () -> AnnotationStyles) {
        let bitmap = ShotBitmap(image: frame, displaySize: displaySize)
        let viewport = CGRect(origin: .zero, size: bitmap.size)
        guard let image = bitmap.crop(viewport) else { return nil }
        self.image = image
        mosaicSource = ShotMosaicSource(bitmap: bitmap)
        history = previous.map { $0.history.remappingMosaics(from: $0.mosaicSource.viewport, to: viewport) } ?? .init()
        annotation = previous?.annotation ?? ShotAnnotationState(defaults: defaults())
    }

    var hasUnsavedAnnotations: Bool { history.canUndo || history.canRedo }

    @MainActor
    func rendered() -> NSImage? {
        image.annotated(with: history.annotations, pixelViewport: mosaicSource.viewport)
    }

    @MainActor
    func renderedAnnotations() -> CGImage? {
        guard !history.annotations.isEmpty else { return nil }
        let viewport = mosaicSource.viewport
        let renderer = ImageRenderer(
            content:
                AnnotationLayer(image: nil, preview: .init(annotations: history.annotations), pixelViewport: viewport)
                .frame(width: viewport.width, height: viewport.height)
        )
        return renderer.cgImage
    }
}
