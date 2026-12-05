import AppKit

final class PinnedShotResizeHandle: NSImageView {
    var onDrag: ((NSEvent) -> Void)?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }

    override func mouseDown(with event: NSEvent) { onDrag?(event) }
    override func mouseDragged(with event: NSEvent) { onDrag?(event) }
    override func mouseUp(with event: NSEvent) { onDrag?(event) }

    override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }
}
