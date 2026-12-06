import AppKit

final class QuickShotToolbar: NSView {
    enum Action: Equatable {
        case tool(Annotation.Kind?)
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
    private var tools: [(QuickShotButton, Annotation.Kind?)] = []
    private let undo: QuickShotButton
    private let redo: QuickShotButton
    /// Shared with the style panel, which reads as part of the toolbar.
    static let surface = NSColor(srgbRed: 41 / 255, green: 45 / 255, blue: 52 / 255, alpha: 1)
    static let edge = NSColor.white.withAlphaComponent(0.13)
    private static let scrollingIcon = Localization.bundle
        .url(forResource: "ScrollingCapture", withExtension: "svg", subdirectory: "icon")
        .flatMap(NSImage.init(contentsOf:))

    var accent = NSColor.controlAccentColor {
        didSet { tintTools() }
    }

    convenience init(fixed: Bool, allowsScrolling: Bool = false, perform: @escaping (Action) -> Void) {
        self.init(mode: .primary(fixed: fixed, allowsScrolling: allowsScrolling), perform: perform)
    }

    init(mode: Mode, perform: @escaping (Action) -> Void) {
        undo = QuickShotButton(symbol: "arrow.uturn.backward", title: .shotEditorUndo) { perform(.undo) }
        redo = QuickShotButton(symbol: "arrow.uturn.forward", title: .shotEditorRedo) { perform(.redo) }
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = Self.surface.cgColor
        layer?.cornerRadius = 21
        layer?.borderWidth = 1
        layer?.borderColor = Self.edge.cgColor
        layer?.shadowColor = NSColor.black.cgColor
        layer?.shadowOpacity = 0.4
        layer?.shadowRadius = 8
        layer?.shadowOffset = CGSize(width: 0, height: -5)
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel(String(localized: .shotAfterQuickActions))

        switch mode {
        case .primary(let fixed, let allowsScrolling):
            addPrimary(fixed: fixed, allowsScrolling: allowsScrolling, perform: perform)
        case .scrolling:
            addCancel(perform)
            addOutput(.pin, perform)
            addOutput(.recognize, perform)
            addOutput(.editor, perform)
            addScroll(selected: true, perform)
            addOutput(.save, perform, symbol: "square.and.arrow.down")
            addOutput(.copy, perform)
            setOutputEnabled(false)
            tintTools()
        }
    }

    private func addPrimary(fixed: Bool, allowsScrolling: Bool, perform: @escaping (Action) -> Void) {
        if !fixed {
            let move = QuickShotButton(symbol: "arrow.up.and.down.and.arrow.left.and.right", title: .shotSelectionMove) {
                perform(.tool(nil))
            }
            tools.append((move, nil))
        }
        tools += Annotation.Kind.quickShotOrder.map { kind in
            (QuickShotButton(symbol: kind.symbol, title: kind.title) { perform(.tool(kind)) }, kind)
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
        addSubview(QuickShotButton(symbol: "xmark", title: .commonCancel, cancel: true) { perform(.cancel) })
    }

    private func addScroll(selected: Bool, _ perform: @escaping (Action) -> Void) {
        let button = QuickShotButton(symbol: "macwindow.badge.plus", title: .shotScroll) { perform(.scroll) }
        button.setTemplateImage(Self.scrollingIcon, side: 24)
        button.isSelectedTool = selected
        scroll = button
        addSubview(button)
    }

    private func addOutput(_ output: QuickShotOutput, _ perform: @escaping (Action) -> Void, symbol: String? = nil) {
        let presentation: (String, LocalizedStringResource)
        switch output {
        case .pin: presentation = ("pin.fill", .shotScrollPin)
        case .recognize: presentation = ("text.viewfinder", .shotText)
        case .editor: presentation = ("macwindow", .shotAfterEditor)
        case .save: presentation = ("folder", .shotEditorSaveToFolder)
        case .saveAs: presentation = ("square.and.arrow.down", .shotEditorSaveAs)
        case .copy: presentation = ("doc.on.doc", .shotEditorCopy)
        }
        let button = QuickShotButton(symbol: symbol ?? presentation.0, title: presentation.1) { perform(.output(output)) }
        outputButtons.append(button)
        addSubview(button)
    }

    func setOutputEnabled(_ enabled: Bool) {
        outputButtons.forEach { $0.isEnabled = enabled }
    }

    required init?(coder: NSCoder) { nil }
    override var isFlipped: Bool { true }

    override func mouseDown(with event: NSEvent) {}

    private func addDivider() {
        let divider = NSView()
        divider.wantsLayer = true
        divider.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.2).cgColor
        addSubview(divider)
    }

    func update(tool: Annotation.Kind?, history: AnnotationHistory) {
        for (button, kind) in tools { button.isSelectedTool = kind == tool }
        tintTools()
        undo.isEnabled = history.canUndo
        redo.isEnabled = history.canRedo
    }

    func anchor(for tool: Annotation.Kind) -> CGRect? {
        guard let button = tools.first(where: { $0.1 == tool })?.0 else { return nil }
        return convert(button.frame, to: superview)
    }

    private func tintTools() {
        scroll?.contentTintColor = scroll?.isSelectedTool == true ? QuickShotBackdrop.accent : QuickShotButton.toolInk
        for (button, kind) in tools where kind != nil {
            button.contentTintColor = button.isSelectedTool == true ? accent : QuickShotButton.toolInk
        }
    }

    func fittedSize(availableWidth: CGFloat) -> CGSize {
        let layout = QuickShotLayout.toolbar(dividers: subviews.map { !($0 is QuickShotButton) },
                                             availableWidth: availableWidth)
        for (view, slot) in zip(subviews, layout.frames) {
            view.frame = view is QuickShotButton ? slot
                : CGRect(x: slot.midX, y: slot.midY - 7.5, width: 1, height: 15)
        }
        return layout.size
    }
}
