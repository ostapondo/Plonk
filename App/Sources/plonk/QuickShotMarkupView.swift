import SwiftUI

final class QuickShotMarkupView: NSHostingView<AnnotationLayer> {
    init(frame: CGRect, image: CGImage, mosaicSource: ShotMosaicSource) {
        super.init(rootView: AnnotationLayer(image: Image(decorative: image, scale: 1),
                                             annotations: [], pixelViewport: mosaicSource.viewport,
                                             mosaicSource: mosaicSource))
        self.frame = frame
        sizingOptions = []
    }

    required init(rootView: AnnotationLayer) { super.init(rootView: rootView) }
    @objc required dynamic init?(coder: NSCoder) { nil }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func show(_ markup: ShotMarkup, clippedTo frame: CGRect?, pixelSelection: CGRect?,
              selection: ShapeControls.Selection? = nil, backdrop: QuickShotBackdrop? = nil) {
        let current = rootView
        rootView = AnnotationLayer(image: current.image, annotations: frame == nil ? [] : markup.visibleMarks,
                                   live: frame == nil ? nil : markup.interaction.live, selectedMark: markup.selectedMark,
                                   selection: selection, clip: frame,
                                   pixelViewport: current.pixelViewport, mosaicSource: current.mosaicSource,
                                   mosaicClip: pixelSelection, selectionOverlay: backdrop.map { $0.draw(in:bounds:) })
    }
}
