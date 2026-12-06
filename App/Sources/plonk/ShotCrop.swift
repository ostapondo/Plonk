import AppKit

struct ShotCrop {
    let image: NSImage
    let history: AnnotationHistory
    let rect: CGRect
    let mosaicSource: ShotMosaicSource
    let scrollable: Bool

    init?(bitmap: ShotBitmap, rect: CGRect, history: AnnotationHistory, scrollable: Bool = false) {
        guard let image = bitmap.crop(rect) else { return nil }
        let selection = ShotSelection(pixels: bitmap.size, view: bitmap.displaySize)
        self.image = image
        self.history = history.rebased(to: selection.unitRect(rect))
        self.rect = rect
        self.scrollable = scrollable
        mosaicSource = ShotMosaicSource(bitmap: bitmap, viewport: rect)
    }

    @MainActor
    func rendered() -> NSImage? {
        image.annotated(with: history.annotations, pixelViewport: rect)
    }
}
