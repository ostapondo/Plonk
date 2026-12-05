import AppKit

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

    var hasUnsavedAnnotations: Bool { history.canUndo || history.canRedo }

    @MainActor
    func rendered() -> NSImage? {
        image.annotated(with: history.annotations, pixelViewport: mosaicSource.viewport)
    }
}
