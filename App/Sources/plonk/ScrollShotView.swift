import AppKit

final class ScrollShotView: NSView {
    private let selection: CGRect
    private let safeArea: CGRect
    private lazy var toolbar = QuickShotToolbar(mode: .scrolling) { [weak self] in self?.onAction?($0) }
    private let preview = NSImageView()
    var onAction: ((QuickShotToolbar.Action) -> Void)?
    var onWheel: ((NSEvent) -> Void)?

    init(frame: CGRect, selection: CGRect, safeArea: CGRect) {
        self.selection = selection
        self.safeArea = safeArea
        super.init(frame: frame)
        let shade = QuickShotBackdrop(frame: bounds, fixed: false, handles: false)
        shade.selection = selection
        addSubview(shade)
        preview.imageScaling = .scaleAxesIndependently
        preview.setAccessibilityElement(false)
        addSubview(preview)

        let format = FloatingPointFormatStyle<CGFloat>(locale: Localization.locale).precision(.fractionLength(0...2))
        let size = String(localized: .shotScrollDimensions(selection.width.formatted(format),
                                                           selection.height.formatted(format)))
        let dimensions = NSTextField(labelWithString: size)
        dimensions.alignment = .center
        dimensions.font = .monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
        dimensions.textColor = .white
        dimensions.wantsLayer = true
        dimensions.layer?.backgroundColor = QuickShotBackdrop.accent.cgColor
        dimensions.layer?.cornerRadius = 5
        let badgeSize = CGSize(width: dimensions.intrinsicContentSize.width + 16, height: 24)
        let barSize = toolbar.fittedSize(availableWidth: safeArea.width - 2 * QuickShotLayout.controlInset)
        let placement = QuickShotLayout.place(dimensions: badgeSize, toolbar: barSize, selection: selection,
                                              area: safeArea, trailingToolbar: true)
        dimensions.frame = placement.dimensions
        addSubview(dimensions)
        toolbar.frame = placement.toolbar
        addSubview(toolbar)
    }

    required init?(coder: NSCoder) { nil }
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    override func resetCursorRects() { addCursorRect(bounds, cursor: .arrow) }
    override func mouseDown(with event: NSEvent) {}
    override func scrollWheel(with event: NSEvent) { onWheel?(event) }

    func updatePreview(_ image: CGImage, size: CGSize) {
        preview.frame = ScrollShotLayout.preview(image: size, selection: selection, area: safeArea, avoiding: toolbar.frame)
        preview.image = NSImage(cgImage: image, size: .zero)
    }

    func setOutputEnabled(_ enabled: Bool) { toolbar.setOutputEnabled(enabled) }
}
