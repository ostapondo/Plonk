import AppKit

struct ShotCrop {
    let image: NSImage
    let history: AnnotationHistory
    let rect: CGRect
    let mosaicSource: ShotMosaicSource

    init?(bitmap: ShotBitmap, rect: CGRect, history: AnnotationHistory) {
        guard let image = bitmap.crop(rect) else { return nil }
        let selection = ShotSelection(pixels: bitmap.size, view: bitmap.displaySize)
        self.image = image
        self.history = history.rebased(to: selection.unitRect(rect))
        self.rect = rect
        mosaicSource = ShotMosaicSource(bitmap: bitmap, viewport: rect)
    }

    @MainActor
    func rendered() -> NSImage? {
        image.annotated(with: history.annotations, pixelViewport: rect, mosaicSource: mosaicSource)
    }
}
