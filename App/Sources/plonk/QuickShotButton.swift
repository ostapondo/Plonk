import AppKit

final class QuickShotButton: NSButton {
    static let iconSide: CGFloat = 24
    static let toolInk = NSColor(srgbRed: 228 / 255, green: 232 / 255, blue: 238 / 255, alpha: 1)

    private let invoke: () -> Void
    var tooltipTitle: LocalizedStringResource
    var isSelectedTool: Bool? {
        didSet {
            guard isSelectedTool != oldValue else { return }
            setAccessibilityValue(isSelectedTool.map { NSNumber(value: $0) })
        }
    }

    init(
        symbol: String, icon: NSImage? = nil, title: LocalizedStringResource,
        cancel: Bool = false, invoke: @escaping () -> Void
    ) {
        self.invoke = invoke
        tooltipTitle = title
        super.init(frame: .zero)
        let label = String(localized: title)
        imagePosition = .imageOnly
        isBordered = false
        let tint =
            cancel
            ? NSColor(srgbRed: 1, green: 92 / 255, blue: 103 / 255, alpha: 1)
            : Self.toolInk
        contentTintColor = tint
        focusRingType = .exterior
        toolTip = label
        setAccessibilityLabel(label)
        if let icon {
            setTemplateImage(icon, side: Self.iconSide, tint: tint)
        } else {
            image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)?
                .withSymbolConfiguration(.init(pointSize: 17, weight: .medium))
        }
        target = self
        action = #selector(activate)
    }

    required init?(coder: NSCoder) { nil }

    func setTemplateImage(_ source: NSImage?, side: CGFloat, tint: NSColor) {
        contentTintColor = tint
        guard let icon = source?.copy() as? NSImage else { return }
        icon.isTemplate = true
        icon.size = CGSize(width: side, height: side)
        image = icon
        imageScaling = .scaleNone
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        (superview as? QuickShotToolbar)?.dismissTooltip()
        super.mouseDown(with: event)
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: isEnabled ? .pointingHand : .arrow)
    }

    @objc private func activate() { invoke() }
}
