import AppKit

final class PinnedShotSurface: PinnedShotHoverView {
    var onDrag: ((NSEvent) -> Void)?
    private let annotationLayer = CALayer()

    var image: CGImage? {
        didSet { layer?.contents = image }
    }

    var annotationImage: CGImage? {
        didSet { annotationLayer.contents = annotationImage }
    }

    init(size: CGSize) {
        super.init(frame: CGRect(origin: .zero, size: size))
        wantsLayer = true
        layer?.contentsGravity = .resize
        annotationLayer.contentsGravity = .resize
        annotationLayer.frame = bounds
        annotationLayer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
        annotationLayer.actions = ["contents": NSNull(), "bounds": NSNull(), "position": NSNull()]
        layer?.addSublayer(annotationLayer)
        autoresizingMask = [.width, .height]
    }

    required init?(coder: NSCoder) { nil }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }

    override func mouseDown(with event: NSEvent) { onDrag?(event) }
    override func mouseDragged(with event: NSEvent) { onDrag?(event) }
    override func mouseUp(with event: NSEvent) { onDrag?(event) }
}
