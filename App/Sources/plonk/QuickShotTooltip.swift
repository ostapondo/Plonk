import AppKit

final class QuickShotTooltip: NSPanel {
    private let label = NSTextField(labelWithString: "")

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        animationBehavior = .none
        hasShadow = true
        ignoresMouseEvents = true
        hidesOnDeactivate = false

        let background = NSView()
        background.wantsLayer = true
        background.layer?.backgroundColor = QuickShotToolbar.surface.cgColor
        background.layer?.cornerRadius = 6
        background.layer?.borderWidth = 1
        background.layer?.borderColor = QuickShotToolbar.edge.cgColor
        label.font = .systemFont(ofSize: 12, weight: .medium)
        label.textColor = QuickShotButton.toolInk
        label.setAccessibilityElement(false)
        background.addSubview(label)
        contentView = background
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func show(for button: QuickShotButton, in toolbar: QuickShotToolbar) {
        guard let window = toolbar.window, let screen = window.screen else { return }
        let barFrame = window.convertToScreen(toolbar.convert(toolbar.bounds, to: nil))
        let buttonFrame = window.convertToScreen(button.convert(button.bounds, to: nil))
        label.stringValue = String(localized: button.tooltipTitle)
        let labelSize = label.intrinsicContentSize
        let size = CGSize(width: ceil(labelSize.width) + 18, height: ceil(labelSize.height) + 10)
        let frame = QuickShotLayout.tooltip(size: size, anchorX: buttonFrame.midX, toolbar: barFrame,
                                           area: screen.visibleFrame)
        level = NSWindow.Level(rawValue: window.level.rawValue + 1)
        collectionBehavior = window.collectionBehavior
        setFrame(frame, display: false)
        label.frame = CGRect(origin: .zero, size: frame.size).insetBy(dx: 9, dy: 5)
        if parent !== window { window.addChildWindow(self, ordered: .above) }
        orderFrontRegardless()
    }
}
