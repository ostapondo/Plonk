import AppKit

final class ScrollShotControls: NSPanel {
    init(toolbar: QuickShotToolbar, frame: CGRect, over window: QuickShotWindow) {
        super.init(
            contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        setFrame(frame, display: false)
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = NSColor.black.withAlphaComponent(0.01)
        animationBehavior = .none
        hidesOnDeactivate = false
        acceptsMouseMovedEvents = true
        level = NSWindow.Level(rawValue: window.level.rawValue + 1)
        collectionBehavior = window.collectionBehavior
        toolbar.frame = CGRect(origin: .zero, size: frame.size)
        contentView = toolbar
    }

    override var canBecomeKey: Bool { false }
}
