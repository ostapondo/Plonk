import AppKit

final class QuickShotToolbar: NSView {
    enum Action: Equatable {
        case tool(Annotation.Kind?)
        case undo
        case redo
        case cancel
        case output(QuickShotOutput)
    }

    private var tools: [(QuickShotButton, Annotation.Kind?)] = []
    private let undo: QuickShotButton
    private let redo: QuickShotButton
    private var nextStepNumber: Int?
    /// Shared with the style panel, which reads as part of the toolbar.
    static let surface = NSColor(srgbRed: 41 / 255, green: 45 / 255, blue: 52 / 255, alpha: 1)
    static let edge = NSColor.white.withAlphaComponent(0.13)

    var accent = NSColor.controlAccentColor {
        didSet { tintTools() }
    }

    init(fixed: Bool, perform: @escaping (Action) -> Void) {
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

        if !fixed {
            let move = QuickShotButton(symbol: "arrow.up.and.down.and.arrow.left.and.right", title: .shotSelectionMove) {
                perform(.tool(nil))
            }
            tools.append((move, nil))
        }
        tools += Annotation.Kind.quickShotOrder.map { kind in
            let button = QuickShotButton(symbol: kind.symbol, title: kind.title) { perform(.tool(kind)) }
            if kind == .text { button.setGlyph(.annotationTextGlyph) }
            if kind == .stepNumber { button.toolTip = String(localized: .toolStepNumberHelp) }
            return (button, kind)
        }
        tools.forEach { addSubview($0.0) }
        addDivider()
        addSubview(undo)
        addSubview(redo)
        addDivider()
        addSubview(QuickShotButton(symbol: "xmark", title: .commonCancel, cancel: true) { perform(.cancel) })
        let actions: [(String, LocalizedStringResource, QuickShotOutput)] = [
            ("macwindow", .shotAfterEditor, .editor),
            ("folder", .shotEditorSaveToFolder, .save),
            ("square.and.arrow.down", .shotEditorSaveAs, .saveAs),
            ("doc.on.doc", .shotEditorCopy, .copy),
        ]
        for (symbol, title, output) in actions {
            addSubview(QuickShotButton(symbol: symbol, title: title) { perform(.output(output)) })
        }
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

    func update(tool: Annotation.Kind?, canUndo: Bool, canRedo: Bool, nextStepNumber: Int = 1) {
        if self.nextStepNumber != nextStepNumber {
            self.nextStepNumber = nextStepNumber
            let button = tools.first(where: { $0.1 == .stepNumber })?.0
            button?.image = StepToolIcon(number: nextStepNumber).templateImage()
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
