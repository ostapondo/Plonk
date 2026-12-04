import AppKit

/// The input layer uses the same unwrapped TextKit layout as the exported marks.
final class ShotTextInput: NSView, NSTextViewDelegate {
    private var editor: Editor?
    private var imageFrame = CGRect.zero
    private var clip = CGRect.zero
    private var mark: Annotation?
    weak var canvas: NSView?
    var onFinish: (() -> Void)?
    var onChange: (() -> Void)?

    override var isFlipped: Bool { true }
    var canUndo: Bool { editor?.undoManager?.canUndo == true }
    var canRedo: Bool { editor?.undoManager?.canRedo == true }

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.masksToBounds = true
    }

    required init?(coder: NSCoder) { nil }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard editor != nil, frame.contains(point), let hit = super.hitTest(point), hit !== self else { return nil }
        return hit
    }

    func setViewport(image: CGRect, clip: CGRect) {
        imageFrame = image
        self.clip = clip
        placeEditor()
    }

    func begin(_ mark: Annotation, caretAt point: CGPoint?) {
        guard let text = mark.text, let style = mark.textStyle else { return }
        let editor = Editor(onFinish: onFinish, onChange: onChange)
        self.editor = editor
        self.mark = mark
        editor.delegate = self
        editor.string = text.content
        editor.apply(style)
        editor.undoManager?.removeAllActions()
        addSubview(editor)
        placeEditor()
        focus()
        if let point, let canvas {
            let local = editor.convert(point, from: canvas)
            editor.setSelectedRange(NSRange(location: editor.characterIndexForInsertion(at: local), length: 0))
        }
    }

    func finish() -> String? {
        guard let editor else { return nil }
        let content = editor.committedString
        if let canvas { window?.makeFirstResponder(canvas) }
        editor.removeFromSuperview()
        self.editor = nil
        mark = nil
        return content
    }

    func focus() {
        guard let editor, let window else { return }
        if window.firstResponder !== editor { window.makeFirstResponder(editor) }
    }

    func updateStyle(_ mark: Annotation, undo: @escaping () -> Void) {
        guard let editor, let style = mark.textStyle else { return }
        editor.breakUndoCoalescing()
        editor.undoManager?.registerUndo(withTarget: self) { _ in undo() }
        self.mark = mark
        editor.apply(style)
        placeEditor()
    }

    func stepHistory(redo: Bool) {
        editor?.stepHistory(redo: redo)
        focus()
    }

    func textDidChange(_ notification: Notification) {
        placeEditor()
        onChange?()
    }

    private func placeEditor() {
        guard let editor, let mark, let text = mark.text, let container = editor.textContainer,
              imageFrame.width > 0 else { return }
        frame = clip
        isHidden = clip.isEmpty
        let origin = mark.textOrigin(in: imageFrame.size)
        let scale = imageFrame.width * text.pointFraction
        let measured = ShotTextLayout.size(of: container)
        let size = CGSize(width: max(measured.width + 2, CGFloat(text.fontSize)),
                          height: max(measured.height, CGFloat(text.fontSize) * 1.2))
        let frame = CGRect(x: imageFrame.minX + origin.x - clip.minX,
                           y: imageFrame.minY + origin.y - clip.minY,
                           width: size.width * scale, height: size.height * scale)
        let bounds = CGRect(origin: .zero, size: size)
        if editor.frame != frame { editor.frame = frame }
        if editor.bounds != bounds { editor.bounds = bounds }
        editor.layoutOutline(scale: scale)
        editor.inputContext?.invalidateCharacterCoordinates()
    }

    private final class Editor: NSTextView {
        private let outline = CAShapeLayer()
        private let storage = NSTextStorage()
        private let draftUndo = UndoManager()
        private let onFinish: (() -> Void)?
        private let onChange: (() -> Void)?
        private var style: AnnotationStyle?
        private var textBeforeComposition: String?
        var committedString: String { hasMarkedText() ? textBeforeComposition ?? string : string }
        override var undoManager: UndoManager? { draftUndo }

        init(onFinish: (() -> Void)?, onChange: (() -> Void)?) {
            self.onFinish = onFinish
            self.onChange = onChange
            let manager = NSLayoutManager()
            let container = ShotTextLayout.makeContainer()
            storage.addLayoutManager(manager)
            manager.addTextContainer(container)
            super.init(frame: .zero, textContainer: container)
            isRichText = false
            importsGraphics = false
            drawsBackground = false
            textContainerInset = .zero
            isHorizontallyResizable = false
            isVerticallyResizable = false
            allowsUndo = true
            isAutomaticQuoteSubstitutionEnabled = false
            isAutomaticDashSubstitutionEnabled = false
            isAutomaticTextReplacementEnabled = false
            usesFindPanel = false
            wantsLayer = true
            outline.fillColor = nil
            layer?.addSublayer(outline)
            setAccessibilityLabel(String(localized: .toolText))
        }

        required init?(coder: NSCoder) { nil }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        func apply(_ style: AnnotationStyle) {
            self.style = style
            let attributes = ShotTextLayout.attributes(for: style)
            draftUndo.disableUndoRegistration()
            if let storage = textStorage {
                storage.addAttributes(attributes, range: NSRange(location: 0, length: storage.length))
            }
            typingAttributes = attributes
            insertionPointColor = NSColor(style.color.paint)
            outline.strokeColor = insertionPointColor.cgColor
            draftUndo.enableUndoRegistration()
        }

        func layoutOutline(scale: CGFloat) {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            outline.frame = bounds
            outline.lineWidth = 1 / scale
            outline.lineDashPattern = [2, 2]
            let inset = outline.lineWidth / 2
            outline.path = CGPath(rect: bounds.insetBy(dx: inset, dy: inset), transform: nil)
            CATransaction.commit()
        }

        override func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
            // A provisional conversion can replace a selection the committed draft still needs.
            if !hasMarkedText() { textBeforeComposition = self.string }
            super.setMarkedText(string, selectedRange: selectedRange, replacementRange: replacementRange)
        }

        override func paste(_ sender: Any?) { pasteAsPlainText(sender) }

        override func cancelOperation(_ sender: Any?) {
            if hasMarkedText() { super.cancelOperation(sender) }
            else { onFinish?() }
        }

        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            guard window?.firstResponder === self, !hasMarkedText() else {
                return super.performKeyEquivalent(with: event)
            }
            switch ShotKeyCommand(keyCode: Int(event.keyCode), characters: event.charactersIgnoringModifiers,
                                  flags: event.modifierFlags, repeating: event.isARepeat) {
            case .undo: stepHistory(redo: false)
            case .redo: stepHistory(redo: true)
            case .save: break
            default: return super.performKeyEquivalent(with: event)
            }
            return true
        }

        func stepHistory(redo: Bool) {
            guard !hasMarkedText() else { return }
            breakUndoCoalescing()
            if redo { draftUndo.redo() } else { draftUndo.undo() }
            if let style { apply(style) }
            onChange?()
        }
    }
}
