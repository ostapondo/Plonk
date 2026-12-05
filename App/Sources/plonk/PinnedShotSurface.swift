import AppKit

final class PinnedShotSurface: PinnedShotHoverView {
    var onDrag: ((NSEvent) -> Void)?
    var onMagnify: ((NSEvent) -> Void)?

    var image: CGImage? {
        didSet { layer?.contents = image }
    }

    init(size: CGSize) {
        super.init(frame: CGRect(origin: .zero, size: size))
        wantsLayer = true
        layer?.contentsGravity = .resize
        autoresizingMask = [.width, .height]
    }

    required init?(coder: NSCoder) { nil }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }

    override func mouseDown(with event: NSEvent) { onDrag?(event) }
    override func mouseDragged(with event: NSEvent) { onDrag?(event) }
    override func mouseUp(with event: NSEvent) { onDrag?(event) }
    override func magnify(with event: NSEvent) { onMagnify?(event) }
}
