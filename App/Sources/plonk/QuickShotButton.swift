import AppKit

final class QuickShotButton: NSButton {
    static let toolInk = NSColor(srgbRed: 238 / 255, green: 241 / 255, blue: 245 / 255, alpha: 1)

    private let invoke: () -> Void
    var tooltipTitle: LocalizedStringResource
    var isSelectedTool: Bool? {
        didSet {
            guard isSelectedTool != oldValue else { return }
            setAccessibilityValue(isSelectedTool.map { NSNumber(value: $0) })
        }
    }

    init(symbol: String, title: LocalizedStringResource, cancel: Bool = false, invoke: @escaping () -> Void) {
        self.invoke = invoke
        tooltipTitle = title
        super.init(frame: .zero)
        let label = String(localized: title)
        imagePosition = .imageOnly
        isBordered = false
        contentTintColor = cancel ? NSColor(srgbRed: 1, green: 115 / 255, blue: 123 / 255, alpha: 1)
            : Self.toolInk
        focusRingType = .exterior
        toolTip = label
        setAccessibilityLabel(label)
        setSymbol(symbol)
        target = self
        action = #selector(activate)
    }

    required init?(coder: NSCoder) { nil }

    func setSymbol(_ symbol: String) {
        image = NSImage(systemSymbolName: symbol, accessibilityDescription: accessibilityLabel())?
            .withSymbolConfiguration(.init(pointSize: 17, weight: .medium))
    }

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

    func setGlyph(_ glyph: LocalizedStringResource) {
        image = nil
        imagePosition = .noImage
        title = String(localized: glyph)
        font = .systemFont(ofSize: 17, weight: .medium)
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: isEnabled ? .pointingHand : .arrow)
    }

    @objc private func activate() { invoke() }
}
