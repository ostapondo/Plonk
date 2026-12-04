import AppKit

/// The input layer uses the same unwrapped TextKit layout as the exported marks.
final class ShotTextInput: NSView, NSTextViewDelegate {
    private var editor: Editor?
    private var imageFrame = CGRect.zero
    private var clip = CGRect.zero
    private var mark: Annotation?
    weak var canvas: NSView?
    var onEscape: (() -> Void)?
    var onStepHistory: ((Bool) -> Void)?
    var onChange: (() -> Void)?

    override var isFlipped: Bool { true }
    var committedContent: String? { editor?.committedString }
    var committedSelection: NSRange? { editor?.committedSelection }
    var hasMarkedText: Bool { editor?.hasMarkedText() == true }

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
        guard imageFrame != image || self.clip != clip else { return }
        imageFrame = image
        self.clip = clip
        placeEditor()
    }

    func begin(_ mark: Annotation, caretAt point: CGPoint?, selection: NSRange? = nil) {
        guard let text = mark.text, let style = mark.textStyle else { return }
        let editor = Editor(onEscape: onEscape, onStepHistory: onStepHistory) { [weak self] in self?.updateAfterEdit() }
        self.editor = editor
        self.mark = mark
        editor.delegate = self
        editor.string = text.content
        editor.apply(style)
        addSubview(editor)
        placeEditor()
        focus()
        if let selection {
            editor.setSelectedRange(selection)
        } else if let point, let canvas {
            let local = editor.convert(point, from: canvas)
            editor.setSelectedRange(NSRange(location: editor.characterIndexForInsertion(at: local), length: 0))
        }
    }

    func finish() {
        guard let editor else { return }
        if let canvas { window?.makeFirstResponder(canvas) }
        editor.removeFromSuperview()
        self.editor = nil
        mark = nil
    }

    func focus(asInitialResponder: Bool = false) {
        guard let editor, let window else { return }
        if asInitialResponder { window.initialFirstResponder = editor }
        if window.firstResponder !== editor { window.makeFirstResponder(editor) }
    }

    func updateStyle(_ mark: Annotation) {
        guard let editor, let style = mark.textStyle else { return }
        self.mark = mark
        editor.apply(style)
        placeEditor()
    }

    func textDidChange(_ notification: Notification) {
        updateAfterEdit()
    }

    private func updateAfterEdit() {
        placeEditor()
        onChange?()
    }

    private func placeEditor() {
        guard let editor, let mark, let text = mark.text, let container = editor.textContainer,
              imageFrame.width > 0 else { return }
        if frame != clip { frame = clip }
        if isHidden != clip.isEmpty { isHidden = clip.isEmpty }
        let origin = mark.textOrigin(in: imageFrame.size)
        let scale = imageFrame.width * text.pointFraction
        let measured = ShotTextLayout.size(of: container)
        let size = ShotTextLayout.editingSize(for: measured, fontSize: text.fontSize)
        let frame = CGRect(x: imageFrame.minX + origin.x - clip.minX,
                           y: imageFrame.minY + origin.y - clip.minY,
                           width: size.width * scale, height: size.height * scale)
        let bounds = CGRect(origin: .zero, size: size)
        if editor.frame != frame || editor.bounds != bounds {
            if editor.frame != frame { editor.frame = frame }
            if editor.bounds != bounds { editor.bounds = bounds }
            editor.layoutOutline(scale: scale)
        }
        editor.inputContext?.invalidateCharacterCoordinates()
    }

    private final class EditorLayoutManager: NSLayoutManager {
        override func drawBackground(forGlyphRange glyphsToShow: NSRange, at origin: NSPoint) {
            guard let context = NSGraphicsContext.current?.cgContext, let view = firstTextView,
                  view.selectedRanges.contains(where: { $0.rangeValue.length > 0 }) else {
                super.drawBackground(forGlyphRange: glyphsToShow, at: origin)
                return
            }
            // Clip each line separately so a selected newline cannot bleed into the next line's clip.
            enumerateLineFragments(forGlyphRange: glyphsToShow) { _, used, _, lineGlyphs, _ in
                let bounds = CGRect(x: used.minX + origin.x, y: used.minY + origin.y,
                                    width: used.width + ShotTextLayout.trailingPadding, height: used.height)
                context.saveGState()
                context.clip(to: bounds)
                super.drawBackground(forGlyphRange: NSIntersectionRange(glyphsToShow, lineGlyphs), at: origin)
                context.restoreGState()
            }
        }
    }

    private final class Editor: NSTextView {
        private let outline = CAShapeLayer()
        private let storage = NSTextStorage()
        private let onEscape: (() -> Void)?
        private let onStepHistory: ((Bool) -> Void)?
        private let onChange: (() -> Void)?
        private var beforeComposition: (content: String, selection: NSRange)?
        var committedString: String { hasMarkedText() ? beforeComposition?.content ?? string : string }
        var committedSelection: NSRange { hasMarkedText() ? beforeComposition?.selection ?? selectedRange() : selectedRange() }

        init(onEscape: (() -> Void)?, onStepHistory: ((Bool) -> Void)?, onChange: (() -> Void)?) {
            self.onEscape = onEscape
            self.onStepHistory = onStepHistory
            self.onChange = onChange
            let manager = EditorLayoutManager()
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
            allowsUndo = false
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
        override var needsPanelToBecomeKey: Bool { true }

        override func keyDown(with event: NSEvent) {
            if !hasMarkedText(),
               ShotKeyCommand(keyCode: Int(event.keyCode), characters: event.charactersIgnoringModifiers,
                              flags: event.modifierFlags, repeating: event.isARepeat) == .cancel {
                onEscape?()
            } else {
                super.keyDown(with: event)
            }
        }

        func apply(_ style: AnnotationStyle) {
            let attributes = ShotTextLayout.attributes(for: style)
            if let storage = textStorage {
                storage.addAttributes(attributes, range: NSRange(location: 0, length: storage.length))
            }
            typingAttributes = attributes
            insertionPointColor = NSColor(style.color.paint)
            outline.strokeColor = insertionPointColor.cgColor
        }

        func layoutOutline(scale: CGFloat) {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            outline.frame = bounds
            let style = ShotTextLayout.outlineStyle
            outline.lineWidth = style.lineWidth / scale
            outline.lineDashPattern = style.dash.map { NSNumber(value: Double($0 / scale)) }
            let inset = outline.lineWidth / 2
            outline.path = CGPath(rect: bounds.insetBy(dx: inset, dy: inset), transform: nil)
            CATransaction.commit()
        }

        override func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
            // A provisional conversion can replace a selection the committed draft still needs.
            if !hasMarkedText() { beforeComposition = (self.string, self.selectedRange()) }
            super.setMarkedText(string, selectedRange: selectedRange, replacementRange: replacementRange)
            // AppKit does not post textDidChange for updates to the marked text.
            onChange?()
        }

        override func unmarkText() {
            super.unmarkText()
            onChange?()
        }

        override func paste(_ sender: Any?) { pasteAsPlainText(sender) }

        override func cancelOperation(_ sender: Any?) {
            if hasMarkedText() { super.cancelOperation(sender) }
            else { onEscape?() }
        }

        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            guard window?.firstResponder === self, !hasMarkedText() else {
                return super.performKeyEquivalent(with: event)
            }
            switch ShotKeyCommand(keyCode: Int(event.keyCode), characters: event.charactersIgnoringModifiers,
                                  flags: event.modifierFlags, repeating: event.isARepeat) {
            case .undo: onStepHistory?(false)
            case .redo: onStepHistory?(true)
            case .save: break
            default: return super.performKeyEquivalent(with: event)
            }
            return true
        }
    }
}
