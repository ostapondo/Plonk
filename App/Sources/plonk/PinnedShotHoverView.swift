import AppKit

class PinnedShotHoverView: NSView {
    var onPointerChanged: (() -> Void)?
    var onScroll: ((NSEvent) -> Void)?
    var onMagnify: ((NSEvent) -> Void)?
    var makeMenu: (() -> NSMenu?)?
    private var tracking: NSTrackingArea?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let tracking = NSTrackingArea(rect: .zero, options: [.activeAlways, .inVisibleRect, .mouseEnteredAndExited],
                                      owner: self, userInfo: nil)
        addTrackingArea(tracking)
        self.tracking = tracking
    }

    override func mouseEntered(with event: NSEvent) { onPointerChanged?() }

    override func mouseExited(with event: NSEvent) {
        // Moving from the picture into the detached row can deliver exit before enter.
        DispatchQueue.main.async { [weak self] in self?.onPointerChanged?() }
    }

    override func scrollWheel(with event: NSEvent) { onScroll?(event) }
    override func magnify(with event: NSEvent) { onMagnify?(event) }
    override func menu(for event: NSEvent) -> NSMenu? { makeMenu?() }
}
