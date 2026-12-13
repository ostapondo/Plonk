import AppKit
import SwiftUI

final class ScrollShotView: NSView {
    private let selection: CGRect
    private let safeArea: CGRect
    private(set) lazy var toolbar = QuickShotToolbar(mode: .scrolling) { [weak self] in self?.onAction?($0) }
    private(set) var toolbarFrame = CGRect.zero
    private let preview = NSImageView()
    private var progress = ScrollShotProgress()
    private var activeMenu: NSMenu?
    var isModeMenuOpen: Bool { activeMenu != nil }
    var onAction: ((QuickShotToolbar.Action) -> Void)?
    var onSelectMode: ((ShotScrollMode) -> Void)?

    init(frame: CGRect, selection: CGRect, safeArea: CGRect) {
        self.selection = selection
        self.safeArea = safeArea
        super.init(frame: frame)
        let shade = NSHostingView(rootView: Canvas { context, size in
            QuickShotBackdrop(selection: selection, handles: false)
                .draw(in: context, bounds: CGRect(origin: .zero, size: size))
        })
        shade.frame = bounds
        addSubview(shade)
        preview.imageScaling = .scaleProportionallyUpOrDown
        preview.setAccessibilityElement(false)
        addSubview(preview)

        let dimensions = QuickShotDimensions(fixedSize: selection.size)
        let barSize = toolbar.fittedSize(availableWidth: safeArea.width - 2 * QuickShotLayout.controlInset)
        let placement = QuickShotLayout.place(dimensions: dimensions.frame.size, toolbar: barSize, selection: selection,
                                              area: safeArea, trailingToolbar: true)
        dimensions.frame = placement.dimensions
        addSubview(dimensions)
        toolbarFrame = placement.toolbar
        update(progress)
    }

    required init?(coder: NSCoder) { nil }
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    func showModeMenu(at pointOnScreen: CGPoint) {
        guard let window, !isModeMenuOpen, let menu = modeMenu() else { return }
        toolbar.dismissTooltip()
        let point = convert(window.convertPoint(fromScreen: pointOnScreen), from: nil)
        activeMenu = menu
        defer { activeMenu = nil }
        menu.popUp(positioning: nil, at: point, in: self)
    }

    func dismissModeMenu() { activeMenu?.cancelTracking() }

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
                                               avoiding: toolbarFrame)
        preview.image = NSImage(cgImage: image, size: size)
    }

    func update(_ progress: ScrollShotProgress) {
        self.progress = progress
        toolbar.setOutputEnabled(progress.canOutput)
        toolbar.setScrollToggle(enabled: progress.canSwitch(to: progress.mode.other), mode: progress.mode)
    }
}
