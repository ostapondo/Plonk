import AppKit

final class QuickShotToolbar: NSView {
    enum Action: Equatable {
        case tool(Annotation.Kind)
        case undo
        case redo
        case cancel
        case scroll
        case output(QuickShotOutput)
    }

    enum Mode {
        case primary(fixed: Bool, allowsScrolling: Bool)
        case scrolling
    }

    private var scroll: QuickShotButton?
    private var outputButtons: [QuickShotButton] = []
    private var tools: [(QuickShotButton, Annotation.Kind)] = []
    private let undo: QuickShotButton
    private let redo: QuickShotButton
    private var nextStepNumber: Int?
    private let isSecondary: Bool
    private var hoverArea: NSTrackingArea?
    private weak var hoveredButton: QuickShotButton?
    private var hoverDelay: Task<Void, Never>?
    private var tooltip: QuickShotTooltip?
    /// Shared with the style panel, which reads as part of the toolbar.
    static let surface = NSColor(srgbRed: 41 / 255, green: 45 / 255, blue: 52 / 255, alpha: 1)
    static let edge = NSColor.white.withAlphaComponent(0.13)
    private static let scrollingInk = NSColor(srgbRed: 228 / 255, green: 232 / 255, blue: 238 / 255, alpha: 1)
    var accent = NSColor.controlAccentColor {
        didSet { tintTools() }
    }

    convenience init(fixed: Bool, allowsScrolling: Bool = false, perform: @escaping (Action) -> Void) {
        self.init(mode: .primary(fixed: fixed, allowsScrolling: allowsScrolling), perform: perform)
    }

    init(mode: Mode, perform: @escaping (Action) -> Void) {
        if case .scrolling = mode { isSecondary = true } else { isSecondary = false }
        undo = QuickShotButton(
            symbol: "arrow.uturn.backward", icon: ShotIcons.undo,
            title: .shotEditorUndo
        ) { perform(.undo) }
        redo = QuickShotButton(
            symbol: "arrow.uturn.forward", icon: ShotIcons.redo,
            title: .shotEditorRedo
        ) { perform(.redo) }
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor =
            (isSecondary
            ? NSColor(srgbRed: 43 / 255, green: 47 / 255, blue: 53 / 255, alpha: 1)
            : Self.surface).cgColor
        layer?.cornerRadius = isSecondary ? 22 : 21
        layer?.borderWidth = 1
        layer?.borderColor =
            (isSecondary
            ? NSColor(srgbRed: 80 / 255, green: 84 / 255, blue: 90 / 255, alpha: 1)
            : Self.edge).cgColor
        layer?.shadowColor = NSColor.black.cgColor
        layer?.shadowOpacity = isSecondary ? 0.3 : 0.4
        layer?.shadowRadius = isSecondary ? 5 : 8
        layer?.shadowOffset = CGSize(width: 0, height: -5)
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel(String(localized: .shotAfterQuickActions))

        switch mode {
        case .primary(_, let allowsScrolling):
            addPrimary(allowsScrolling: allowsScrolling, perform: perform)
        case .scrolling:
            addCancel(perform)
            addOutput(.recognize, perform)
            addOutput(.editor, perform)
            addScroll(selected: true, perform)
            addOutput(.save, perform)
            addOutput(.copy, perform)
            setOutputEnabled(false)
            setScrollToggle(enabled: false, mode: .manual)
        }
        for case let button as QuickShotButton in subviews { button.toolTip = nil }
    }

    private func addPrimary(allowsScrolling: Bool, perform: @escaping (Action) -> Void) {
        tools = Annotation.Kind.toolbarOrder.map { kind in
            let button = QuickShotButton(
                symbol: kind.symbol, icon: ShotIcons.annotations[kind],
                title: kind.title
            ) { perform(.tool(kind)) }
            return (button, kind)
        }
        tools.forEach { addSubview($0.0) }
        addDivider()
        addSubview(undo)
        addSubview(redo)
        addDivider()
        addCancel(perform)
        addOutput(.editor, perform)
        if allowsScrolling { addScroll(selected: false, perform) }
        addOutput(.save, perform)
        addOutput(.saveAs, perform)
        addOutput(.copy, perform)
    }

    private func addCancel(_ perform: @escaping (Action) -> Void) {
        addSubview(
            QuickShotButton(symbol: "xmark", icon: ShotIcons.close, title: .commonCancel, cancel: true) {
                perform(.cancel)
            })
    }

    private func addScroll(selected: Bool, _ perform: @escaping (Action) -> Void) {
        let button = QuickShotButton(symbol: "macwindow.badge.plus", title: .shotScrollTitle) { perform(.scroll) }
        button.setTemplateImage(
            ShotIcons.load("ScrollingCapture"), side: 24,
            tint: selected ? QuickShotBackdrop.accent : Self.scrollingInk)
        button.tooltipTitle = .shotScroll
        button.isSelectedTool = selected
        scroll = button
        addSubview(button)
    }

    private func addOutput(_ output: QuickShotOutput, _ perform: @escaping (Action) -> Void) {
        let presentation: (String, LocalizedStringResource)
        switch output {
        case .recognize: presentation = ("text.viewfinder", .shortcutCaptureText)
        case .editor: presentation = ("macwindow", .shotAfterEditor)
        case .save:
            presentation =
                isSecondary
                ? ("square.and.arrow.down", .shotScrollSave)
                : ("folder", .shotEditorSaveToFolder)
        case .saveAs: presentation = ("square.and.arrow.down", .shotEditorSaveAs)
        case .copy: presentation = ("doc.on.doc", .shotEditorCopy)
        case .pin: return
        }
        let icon: NSImage?
        switch output {
        case .recognize: icon = ShotIcons.load("RecognizeText")
        case .editor: icon = ShotIcons.load("OpenInEditor")
        case .save: icon = ShotIcons.load(isSecondary ? "Download" : "SaveToFolder")
        case .saveAs: icon = ShotIcons.load("Download")
        case .copy: icon = ShotIcons.load("Copy")
        case .pin: icon = nil
        }
        let button = QuickShotButton(symbol: presentation.0, icon: icon, title: presentation.1) {
            perform(.output(output))
        }
        if isSecondary { button.setTemplateImage(icon, side: 24, tint: Self.scrollingInk) }
        outputButtons.append(button)
        addSubview(button)
    }

    func setOutputEnabled(_ enabled: Bool) {
        outputButtons.forEach { $0.isEnabled = enabled }
    }

    func setScrollToggle(enabled: Bool, mode: ShotScrollMode) {
        guard let scroll else { return }
        scroll.isEnabled = enabled
        let title: LocalizedStringResource = mode == .manual ? .shotScrollStartAutomatic : .shotScrollResumeManual
        guard scroll.tooltipTitle.key != title.key else { return }
        scroll.tooltipTitle = title
        if hoveredButton === scroll, let tooltip, tooltip.isVisible { tooltip.show(for: scroll, in: self) }
    }

    required init?(coder: NSCoder) { nil }
    override var isFlipped: Bool { true }

    override func mouseDown(with event: NSEvent) {}

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea { removeTrackingArea(hoverArea) }
        let area = NSTrackingArea(
            rect: .zero, options: [.activeAlways, .inVisibleRect, .mouseEnteredAndExited, .mouseMoved],
            owner: self, userInfo: nil)
        addTrackingArea(area)
        hoverArea = area
    }

    override func mouseEntered(with event: NSEvent) { mouseMoved(with: event) }
    override func mouseExited(with event: NSEvent) { dismissTooltip() }

    override func mouseMoved(with event: NSEvent) {
        let button = button(at: event.locationInWindow)
        guard button !== hoveredButton else { return }
        dismissTooltip()
        guard let button else { return }
        hoveredButton = button
        hoverDelay = Task { [weak self, weak button] in
            do { try await Task.sleep(for: .milliseconds(450)) } catch { return }
            guard let self, let button, let window else { return }
            guard self.button(at: window.mouseLocationOutsideOfEventStream) === button else {
                return dismissTooltip()
            }
            let panel = tooltip ?? QuickShotTooltip()
            tooltip = panel
            panel.show(for: button, in: self)
        }
    }

    override func viewDidHide() {
        super.viewDidHide()
        dismissTooltip()
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        dismissTooltip()
        super.viewWillMove(toWindow: newWindow)
    }

    func dismissTooltip() {
        guard hoveredButton != nil else { return }
        hoveredButton = nil
        hoverDelay?.cancel()
        hoverDelay = nil
        tooltip?.orderOut(nil)
    }

    private func button(at windowPoint: CGPoint) -> QuickShotButton? {
        guard let window, window.isVisible, window.attachedSheet == nil, !isHiddenOrHasHiddenAncestor else {
            return nil
        }
        let point = convert(windowPoint, from: nil)
        return subviews.first { !$0.isHidden && $0.frame.contains(point) } as? QuickShotButton
    }

    private func addDivider() {
        let divider = NSView()
        divider.wantsLayer = true
        divider.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.2).cgColor
        addSubview(divider)
    }

    func update(tool: Annotation.Kind?, canUndo: Bool, canRedo: Bool, nextStepNumber: Int = 1) {
        if self.nextStepNumber != nextStepNumber {
            self.nextStepNumber = nextStepNumber
            let button = tools.first(where: { $0.1 == .stepNumber })?.0
            button?.setTemplateImage(
                StepToolIcon(number: nextStepNumber).templateImage(),
                side: QuickShotButton.iconSide, tint: QuickShotButton.toolInk)
        }
        for (button, kind) in tools { button.isSelectedTool = kind == tool }
        tintTools()
        undo.isEnabled = canUndo
        redo.isEnabled = canRedo
    }

    func anchor(for tool: Annotation.Kind) -> CGRect? {
        guard let button = tools.first(where: { $0.1 == tool })?.0 else { return nil }
        return convert(button.frame, to: superview)
    }

    private func tintTools() {
        for (button, _) in tools {
            button.contentTintColor = button.isSelectedTool == true ? accent : QuickShotButton.toolInk
        }
    }

    func fittedSize(availableWidth: CGFloat) -> CGSize {
        let layout = QuickShotLayout.toolbar(
            dividers: subviews.map { !($0 is QuickShotButton) },
            availableWidth: availableWidth, secondary: isSecondary)
        for (view, slot) in zip(subviews, layout.frames) {
            view.frame =
                view is QuickShotButton
                ? slot
                : CGRect(x: slot.midX, y: slot.midY - 7.5, width: 1, height: 15)
        }
        return layout.size
    }
}
