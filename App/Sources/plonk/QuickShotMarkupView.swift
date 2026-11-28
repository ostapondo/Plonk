import SwiftUI

final class QuickShotMarkupView: NSHostingView<AnnotationLayer> {
    init(frame: CGRect, mosaicSource: ShotMosaicSource) {
        super.init(rootView: AnnotationLayer(annotations: [], pixelViewport: mosaicSource.viewport,
                                             mosaicSource: mosaicSource))
        self.frame = frame
        sizingOptions = []
    }

    required init(rootView: AnnotationLayer) { super.init(rootView: rootView) }
    @objc required dynamic init?(coder: NSCoder) { nil }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func show(_ history: AnnotationHistory, clippedTo frame: CGRect?, pixelSelection: CGRect?) {
        isHidden = frame == nil
        let current = rootView
        rootView = AnnotationLayer(annotations: history.annotations, live: history.live, clip: frame,
                                   pixelViewport: current.pixelViewport, mosaicSource: current.mosaicSource,
                                   mosaicClip: pixelSelection)
    }
}
