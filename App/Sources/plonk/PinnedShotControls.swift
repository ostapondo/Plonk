import AppKit

final class PinnedShotControls: PinnedShotHoverView {
    private static let buttonSide: CGFloat = 32
    private static let iconSide: CGFloat = 26
    private static let badgeFont = NSFont.systemFont(ofSize: 14)
    static let rowSize = CGSize(width: 156, height: buttonSide + 8)

    private let closeButton: QuickShotButton
    private let unpinButton: QuickShotButton
    private let badge = NSView()
    private let scaleLabel = NSTextField(labelWithString: "")
    private var isInteractive = false
    private var isDetached = false

    init(close: @escaping () -> Void, unpin: @escaping () -> Void) {
        closeButton = QuickShotButton(symbol: "xmark", title: .editClose, cancel: true, invoke: close)
        unpinButton = QuickShotButton(symbol: "pin.fill", title: .shotPinUnpin, invoke: unpin)
        super.init(frame: .zero)
        closeButton.focusRingType = .none
        unpinButton.focusRingType = .none
        closeButton.setTemplateImage(PinnedShotIcons.close, side: Self.iconSide,
                                     tint: NSColor(srgbRed: 1, green: 74 / 255, blue: 77 / 255, alpha: 1))
        unpinButton.setTemplateImage(PinnedShotIcons.pin, side: Self.iconSide,
                                     tint: NSColor(srgbRed: 0, green: 142 / 255, blue: 247 / 255, alpha: 1))
        Self.style(closeButton, white: 44, radius: Self.buttonSide / 2, border: 1, borderOpacity: 0.74,
                   shadowOffset: 1, shadowRadius: 1.5, shadowOpacity: 0.3)
        Self.style(unpinButton, white: 44, radius: Self.buttonSide / 2, border: 0.75, borderOpacity: 0.74,
                   shadowOffset: 0.75, shadowRadius: 1.125, shadowOpacity: 0.3)
        Self.style(badge, white: 49, radius: 8, border: 1, borderOpacity: 0.8,
                   shadowOffset: 1, shadowRadius: 1.5, shadowOpacity: 0.32)
        scaleLabel.font = Self.badgeFont
        scaleLabel.textColor = .white
        for view in [closeButton, unpinButton, badge] { addSubview(view) }
        badge.addSubview(scaleLabel)
        alphaValue = 0
    }

    required init?(coder: NSCoder) { nil }

    private static func style(_ view: NSView, white: CGFloat, radius: CGFloat,
                              border: CGFloat, borderOpacity: CGFloat, shadowOffset: CGFloat,
                              shadowRadius: CGFloat, shadowOpacity: Float) {
        view.wantsLayer = true
        guard let layer = view.layer else { return }
        layer.cornerRadius = radius
        layer.backgroundColor = NSColor(srgbRed: white / 255, green: white / 255, blue: white / 255, alpha: 1).cgColor
        layer.borderWidth = border
        layer.borderColor = NSColor.black.withAlphaComponent(borderOpacity).cgColor
        layer.shadowOffset = CGSize(width: 0, height: -shadowOffset)
        layer.shadowRadius = shadowRadius
        layer.shadowOpacity = shadowOpacity
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard isInteractive, let hit = super.hitTest(point), hit !== self else { return nil }
        return hit === closeButton || hit === unpinButton ? hit : nil
    }

    func setShown(_ shown: Bool) {
        guard shown != isInteractive else { return }
        isInteractive = shown
        NSAnimationContext.runAnimationGroup { context in
            context.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.14
            animator().alphaValue = shown ? 1 : 0
        }
    }

    func arrange(in frame: CGRect, detached: Bool, percent: Int) {
        self.frame = frame
        isDetached = detached
        scaleLabel.stringValue = Self.percentage(percent)
        scaleLabel.sizeToFit()
        needsLayout = true
        layoutSubtreeIfNeeded()
    }

    static func percentage(_ percent: Int) -> String {
        (Double(percent) / 100).formatted(.percent.precision(.fractionLength(0)).locale(Localization.locale))
    }

    override func layout() {
        super.layout()
        let inset: CGFloat = 10
        let side = Self.buttonSide
        let buttonGap: CGFloat = 2
        let badgeGap: CGFloat = 6
        let regularBadgeHeight: CGFloat = 22
        let compact = !isDetached && (bounds.width < 2 * (side + inset) + buttonGap
            || bounds.height < 2 * inset + side + badgeGap + regularBadgeHeight)
        let badgeHeight: CGFloat = compact ? 18 : regularBadgeHeight
        let badgePadding: CGFloat = compact ? 5 : 7
        let textWidth = (scaleLabel.stringValue as NSString).size(withAttributes: [.font: Self.badgeFont]).width
        let badgeWidth = max(38, ceil(textWidth)) + 2 * badgePadding
        let horizontalInset = max(0, min(inset, (bounds.width - 2 * side - buttonGap) / 2))
        let topInset = max(0, min(inset, bounds.height - inset - badgeHeight - side - badgeGap))
        var badgeX = (bounds.width - badgeWidth) / 2 - (compact ? 0.5 : 0)
        var badgeY = inset
        var buttonY = bounds.height - topInset - side
        var closeX = horizontalInset
        var unpinX = bounds.width - horizontalInset - side
        if isDetached {
            let rowWidth = badgeWidth + 2 * (side + inset)
            closeX = (bounds.width - rowWidth) / 2
            badgeX = closeX + side + inset
            badgeY = (bounds.height - badgeHeight) / 2
            buttonY = (bounds.height - side) / 2
            unpinX = badgeX + badgeWidth + inset
        }
        closeButton.frame = CGRect(x: closeX, y: buttonY, width: side, height: side)
        unpinButton.frame = CGRect(x: unpinX, y: buttonY, width: side, height: side)
        badge.frame = CGRect(x: badgeX, y: badgeY, width: badgeWidth, height: badgeHeight)
        scaleLabel.setFrameOrigin(CGPoint(x: (badgeWidth - scaleLabel.frame.width) / 2,
                                          y: (badgeHeight - scaleLabel.frame.height) / 2))
    }
}
