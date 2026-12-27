import AppKit

/// The input layer uses the same unwrapped TextKit layout as the exported marks.
final class ShotTextInput: NSView, NSTextViewDelegate {
    private var editor: Editor?
    private var bubble: ShotStepNoteBubble?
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

    func isVisible(_ mark: Annotation) -> Bool {
        guard imageFrame.width > 0, let badge = mark.stepBadge(in: imageFrame) else { return true }
        return badge.intersects(clip)
    }

    func begin(_ mark: Annotation, caretAt point: CGPoint?, selection: NSRange? = nil) {
        guard let content = mark.draftContent else { return }
        let isStepNote = mark.step != nil
        let editor = Editor(stepNote: isStepNote, onEscape: onEscape, onStepHistory: onStepHistory) { [weak self] in
            self?.updateAfterEdit()
        }
        self.editor = editor
        self.mark = mark
        editor.delegate = self
        editor.string = content
        if isStepNote {
            let paragraph = NSMutableParagraphStyle()
            paragraph.minimumLineHeight = ShotStepNoteBubble.lineHeight
            paragraph.lineBreakMode = .byWordWrapping
            editor.font = .systemFont(ofSize: ShotStepNoteBubble.fontSize)
            editor.textColor = NSColor(srgbRed: 246 / 255, green: 247 / 255, blue: 249 / 255, alpha: 1)
            editor.defaultParagraphStyle = paragraph
            editor.textStorage?.addAttribute(
                .paragraphStyle, value: paragraph,
                range: NSRange(location: 0, length: content.utf16.count))
            editor.typingAttributes[.paragraphStyle] = paragraph
            editor.insertionPointColor = NSColor(srgbRed: 10 / 255, green: 132 / 255, blue: 1, alpha: 1)
            let bubble = ShotStepNoteBubble(editor: editor)
            self.bubble = bubble
            addSubview(bubble)
        } else {
            if let style = mark.textStyle { editor.apply(style) }
            addSubview(editor)
        }
        placeEditor()
        focus()
        if let selection {
            editor.setSelectedRange(selection)
            if isStepNote { editor.scrollRangeToVisible(selection) }
        } else if let point, let canvas {
            let local = editor.convert(point, from: canvas)
            editor.setSelectedRange(NSRange(location: editor.characterIndexForInsertion(at: local), length: 0))
        }
    }

    func finish() {
        guard let editor else { return }
        if let canvas { window?.makeFirstResponder(canvas) }
        bubble?.removeFromSuperview()
        bubble = nil
        editor.removeFromSuperview()
        self.editor = nil
        mark = nil
    }

    func focus(asInitialResponder: Bool = false) {
        guard let editor, let window else { return }
        if asInitialResponder { window.initialFirstResponder = editor }
        if window.firstResponder !== editor { window.makeFirstResponder(editor) }
    }

    func restoreFocus() {
        if editor != nil { focus() } else if let canvas { canvas.window?.makeFirstResponder(canvas) }
    }

    func updateStyle(_ mark: Annotation) {
        guard let editor else { return }
        self.mark = mark
        if let style = mark.textStyle { editor.apply(style) }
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
        guard let editor, let container = editor.textContainer, imageFrame.width > 0 else { return }
        if frame != clip { frame = clip }
        if isHidden != clip.isEmpty { isHidden = clip.isEmpty }
        guard !clip.isEmpty else { return }
        if let bubble, let badge = mark?.stepBadge(in: imageFrame) {
            let first = ShotStepNoteBubble.placement(badge: badge.bounds, clip: clip, height: 0)
            let width = first.textWidth
            let containerSize = CGSize(width: width, height: CGFloat.greatestFiniteMagnitude)
            if container.containerSize != containerSize { container.containerSize = containerSize }
            let documentHeight = ceil(ShotTextLayout.size(of: container).height)
            let placement = ShotStepNoteBubble.placement(
                badge: badge.bounds, clip: clip,
                height: documentHeight)
            bubble.place(placement, clip: clip, documentHeight: documentHeight)
            editor.scrollRangeToVisible(editor.selectedRange())
            editor.inputContext?.invalidateCharacterCoordinates()
            return
        }
        guard let placement = mark?.textPlacement(in: imageFrame) else { return }
        let bounds = placement.editingBounds(for: ShotTextLayout.size(of: container))
        let frame = placement.frame(for: bounds).offsetBy(dx: -clip.minX, dy: -clip.minY)
        if editor.frame != frame || editor.bounds != bounds {
            if editor.frame != frame { editor.frame = frame }
            if editor.bounds != bounds { editor.bounds = bounds }
            editor.layoutOutline(scale: placement.scale)
        }
        editor.inputContext?.invalidateCharacterCoordinates()
    }

    private final class EditorLayoutManager: NSLayoutManager {
        override func drawBackground(forGlyphRange glyphsToShow: NSRange, at origin: NSPoint) {
            guard let context = NSGraphicsContext.current?.cgContext, let view = firstTextView,
                view.selectedRanges.contains(where: { $0.rangeValue.length > 0 })
            else {
                super.drawBackground(forGlyphRange: glyphsToShow, at: origin)
                return
            }
            // Clip each line separately so a selected newline cannot bleed into the next line's clip.
            enumerateLineFragments(forGlyphRange: glyphsToShow) { _, used, _, lineGlyphs, _ in
                let bounds = CGRect(
                    x: used.minX + origin.x, y: used.minY + origin.y,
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
        var committedSelection: NSRange {
            hasMarkedText() ? beforeComposition?.selection ?? selectedRange() : selectedRange()
        }

        init(stepNote: Bool, onEscape: (() -> Void)?, onStepHistory: ((Bool) -> Void)?, onChange: (() -> Void)?) {
            self.onEscape = onEscape
            self.onStepHistory = onStepHistory
            self.onChange = onChange
            let manager = stepNote ? NSLayoutManager() : EditorLayoutManager()
            let container = ShotTextLayout.makeContainer()
            storage.addLayoutManager(manager)
            manager.addTextContainer(container)
            super.init(frame: .zero, textContainer: container)
            isRichText = false
            importsGraphics = false
            drawsBackground = false
            textContainerInset = .zero
            isHorizontallyResizable = false
            isVerticallyResizable = stepNote
            allowsUndo = false
            isAutomaticQuoteSubstitutionEnabled = false
            isAutomaticDashSubstitutionEnabled = false
            isAutomaticTextReplacementEnabled = false
            usesFindPanel = false
            wantsLayer = true
            outline.fillColor = nil
            layer?.addSublayer(outline)
            if stepNote { textContainer?.lineBreakMode = .byWordWrapping }
            setAccessibilityLabel(String(localized: stepNote ? .shotStepNote : .toolText))
        }

        required init?(coder: NSCoder) { nil }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override var needsPanelToBecomeKey: Bool { true }

        override func keyDown(with event: NSEvent) {
            if !hasMarkedText(),
                ShotKeyCommand(
                    keyCode: Int(event.keyCode), characters: event.charactersIgnoringModifiers,
                    flags: event.modifierFlags, repeating: event.isARepeat) == .cancel
            {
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
            if hasMarkedText() { super.cancelOperation(sender) } else { onEscape?() }
        }

        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            guard window?.firstResponder === self, !hasMarkedText() else {
                return super.performKeyEquivalent(with: event)
            }
            switch ShotKeyCommand(
                keyCode: Int(event.keyCode), characters: event.charactersIgnoringModifiers,
                flags: event.modifierFlags, repeating: event.isARepeat)
            {
            case .undo: onStepHistory?(false)
            case .redo: onStepHistory?(true)
            case .save: break
            default: return super.performKeyEquivalent(with: event)
            }
            return true
        }
    }
}
