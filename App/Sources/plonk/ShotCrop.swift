import AppKit

struct ShotCrop {
    let image: NSImage
    let history: AnnotationHistory
    let textDraft: ShotTextDraft?
    let rect: CGRect
    let mosaicSource: ShotMosaicSource
    let scrollable: Bool

    init?(bitmap: ShotBitmap, rect: CGRect, history: AnnotationHistory, textDraft: ShotTextDraft? = nil,
          scrollable: Bool = false) {
        guard let image = bitmap.crop(rect) else { return nil }
        let selection = ShotSelection(pixels: bitmap.size, view: bitmap.displaySize)
        self.image = image
        let unitRect = selection.unitRect(rect)
        self.history = history.rebased(to: unitRect)
        self.textDraft = textDraft.map { ShotTextDraft(mark: $0.mark.rebased(to: unitRect), selection: $0.selection) }
        self.rect = rect
        self.scrollable = scrollable
        mosaicSource = ShotMosaicSource(bitmap: bitmap, viewport: rect)
    }

    @MainActor
    func rendered() -> NSImage? {
        image.annotated(with: history.annotations, pixelViewport: rect)
    }
}
