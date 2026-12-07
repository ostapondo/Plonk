import AppKit

final class ScrollShotView: NSView {
    private let selection: CGRect
    private let safeArea: CGRect
    private let dimensions: QuickShotDimensions
    private lazy var toolbar = QuickShotToolbar(mode: .scrolling) { [weak self] in self?.onAction?($0) }
    private let preview = NSImageView()
    private let status = NSTextField(labelWithString: "")
    private var progress = ScrollShotProgress()
    private(set) var isModeMenuOpen = false
    var onAction: ((QuickShotToolbar.Action) -> Void)?
    var onWheel: ((NSEvent) -> Void)?
    var onSelectMode: ((ShotScrollMode) -> Void)?

    init(frame: CGRect, selection: CGRect, safeArea: CGRect) {
        self.selection = selection
        self.safeArea = safeArea
        dimensions = QuickShotDimensions(fixedSize: selection.size)
        super.init(frame: frame)
        let shade = QuickShotBackdrop(frame: bounds, fixed: false, handles: false)
        shade.selection = selection
        addSubview(shade)
        preview.imageScaling = .scaleProportionallyUpOrDown
        preview.setAccessibilityElement(false)
        addSubview(preview)

        let barSize = toolbar.fittedSize(availableWidth: safeArea.width - 2 * QuickShotLayout.controlInset)
        let placement = QuickShotLayout.place(dimensions: dimensions.frame.size, toolbar: barSize, selection: selection,
                                              area: safeArea, trailingToolbar: true)
        dimensions.frame = placement.dimensions
        addSubview(dimensions)
        toolbar.frame = placement.toolbar
        status.alignment = .center
        status.font = .systemFont(ofSize: 12, weight: .medium)
        status.textColor = .white
        status.lineBreakMode = .byTruncatingTail
        status.wantsLayer = true
        status.layer?.backgroundColor = QuickShotToolbar.surface.cgColor
        status.layer?.cornerRadius = 4
        addSubview(status)
        addSubview(toolbar)
        update(progress)
    }

    required init?(coder: NSCoder) { nil }
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    override func resetCursorRects() { addCursorRect(bounds, cursor: .arrow) }
    override func mouseDown(with event: NSEvent) {}
    override func scrollWheel(with event: NSEvent) { onWheel?(event) }

    override func rightMouseDown(with event: NSEvent) {
        guard selection.contains(convert(event.locationInWindow, from: nil)), let menu = modeMenu() else { return }
        isModeMenuOpen = true
        defer { isModeMenuOpen = false }
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    func modeMenu() -> NSMenu? {
        guard progress.canOpenModeMenu else { return nil }
        let menu = NSMenu()
        menu.autoenablesItems = false
        for mode in ShotScrollMode.allCases {
            let item = NSMenuItem(title: String(localized: mode.title), action: #selector(selectMode(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = mode.rawValue
            item.state = mode == progress.mode ? .on : .off
            item.isEnabled = progress.canSwitch(to: mode)
            menu.addItem(item)
        }
        return menu
    }

    @objc private func selectMode(_ item: NSMenuItem) {
        guard let value = item.representedObject as? String, let mode = ShotScrollMode(rawValue: value) else { return }
        onSelectMode?(mode)
    }

    func updatePreview(_ image: CGImage, size: CGSize) {
        preview.frame = ScrollShotLayout.preview(image: size, selection: selection, area: safeArea,
                                               avoiding: toolbar.frame)
        preview.image = NSImage(cgImage: image, size: size)
        layoutStatus()
    }

    func update(_ progress: ScrollShotProgress) {
        self.progress = progress
        toolbar.setOutputEnabled(progress.canOutput)
        toolbar.setScrollToggle(enabled: progress.canSwitch(to: progress.mode.other), mode: progress.mode)
        let title = progress.status.map { String(localized: $0) } ?? ""
        status.isHidden = title.isEmpty
        if title != status.stringValue {
            status.stringValue = title
            layoutStatus()
        }
    }

    private func layoutStatus() {
        guard !status.isHidden else { return }
        status.frame = ScrollShotLayout.status(size: CGSize(width: status.intrinsicContentSize.width + 16, height: 22),
                                              toolbar: toolbar.frame, area: safeArea,
                                              avoiding: [selection, dimensions.frame, preview.frame])
    }
}
