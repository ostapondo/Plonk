import AppKit

final class PinnedShotControls: PinnedShotHoverView {
    static let rowSize = CGSize(width: 156, height: 32)

    private let closeButton: QuickShotButton
    private let unpinButton: QuickShotButton
    private let resizeHandle = PinnedShotResizeHandle()
    private let badge = NSView()
    private let icon = NSImageView()
    private let scaleLabel = NSTextField(labelWithString: "")
    private var isInteractive = false
    private var isDetached = false

    init(close: @escaping () -> Void, unpin: @escaping () -> Void, resize: @escaping (NSEvent) -> Void) {
        closeButton = QuickShotButton(symbol: "xmark", title: .editClose, cancel: true, invoke: close)
        unpinButton = QuickShotButton(symbol: "pin.fill", title: .shotPinUnpin, invoke: unpin)
        super.init(frame: .zero)
        unpinButton.contentTintColor = .systemBlue
        resizeHandle.onDrag = resize
        resizeHandle.image = NSImage(systemSymbolName: "arrow.down.right",
                                     accessibilityDescription: String(localized: .shotPinResize))?
            .withSymbolConfiguration(.init(pointSize: 11, weight: .medium))
        resizeHandle.contentTintColor = QuickShotButton.toolInk
        resizeHandle.toolTip = String(localized: .shotPinResize)
        scaleLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        scaleLabel.textColor = .white
        icon.contentTintColor = QuickShotButton.toolInk
        for button in [closeButton, unpinButton] {
            button.image = button.image?.withSymbolConfiguration(.init(pointSize: 12, weight: .medium))
        }
        for view in [closeButton, unpinButton, resizeHandle, badge] {
            view.wantsLayer = true
            view.layer?.cornerRadius = 10
            view.layer?.backgroundColor = NSColor(calibratedWhite: 0.13, alpha: 0.85).cgColor
            addSubview(view)
        }
        badge.addSubview(icon)
        badge.addSubview(scaleLabel)
        alphaValue = 0
    }

    required init?(coder: NSCoder) { nil }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard isInteractive, let hit = super.hitTest(point), hit !== self else { return nil }
        return hit === closeButton || hit === unpinButton || hit === resizeHandle ? hit : nil
    }

    func setShown(_ shown: Bool) {
        guard shown != isInteractive else { return }
        isInteractive = shown
        NSAnimationContext.runAnimationGroup { context in
            context.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.14
            animator().alphaValue = shown ? 1 : 0
        }
    }

    func arrange(in frame: CGRect, detached: Bool, mode: ShotPinMode, percent: Int) {
        self.frame = frame
        isDetached = detached
        closeButton.isHidden = false
        unpinButton.isHidden = mode != .still
        scaleLabel.stringValue = Self.percentage(percent)
        scaleLabel.sizeToFit()
        let title = String(localized: mode.title)
        icon.image = NSImage(systemSymbolName: mode == .still ? "photo" : "dot.radiowaves.left.and.right",
                             accessibilityDescription: title)?
            .withSymbolConfiguration(.init(pointSize: 11, weight: .medium))
        badge.toolTip = title
        needsLayout = true
        layoutSubtreeIfNeeded()
    }

    static func percentage(_ percent: Int) -> String {
        (Double(percent) / 100).formatted(.percent.precision(.fractionLength(0)).locale(Localization.locale))
    }

    override func layout() {
        super.layout()
        let inset: CGFloat = 6
        let side: CGFloat = 20
        let badgeHeight: CGFloat = 17
        let badgeWidth = scaleLabel.frame.width + 24
        let badgeY: CGFloat
        let badgeX: CGFloat
        if isDetached {
            let buttonCount: CGFloat = unpinButton.isHidden ? 2 : 3
            var x = max(inset, (bounds.width - buttonCount * (side + inset) - badgeWidth) / 2)
            closeButton.frame = CGRect(x: x, y: inset, width: side, height: side)
            x += side + inset
            if !unpinButton.isHidden {
                unpinButton.frame = CGRect(x: x, y: inset, width: side, height: side)
                x += side + inset
            }
            badgeX = x
            badgeY = (bounds.height - badgeHeight) / 2
            resizeHandle.frame = CGRect(x: x + badgeWidth + inset, y: inset, width: side, height: side)
        } else {
            closeButton.frame = CGRect(x: inset, y: bounds.height - inset - side, width: side, height: side)
            unpinButton.frame = CGRect(x: bounds.width - inset - side, y: closeButton.frame.minY,
                                       width: side, height: side)
            resizeHandle.frame = CGRect(x: bounds.width - inset - side, y: inset, width: side, height: side)
            badgeX = (bounds.width - badgeWidth) / 2
            badgeY = badgeX + badgeWidth <= resizeHandle.frame.minX ? inset : resizeHandle.frame.maxY + 1
        }
        badge.frame = CGRect(x: badgeX, y: badgeY, width: badgeWidth, height: badgeHeight)
        icon.frame = CGRect(x: 4, y: 2, width: 13, height: 13)
        scaleLabel.setFrameOrigin(CGPoint(x: 19, y: (badgeHeight - scaleLabel.frame.height) / 2))
    }
}
