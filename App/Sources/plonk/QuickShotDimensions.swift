import AppKit

final class QuickShotDimensions: NSView, NSTextFieldDelegate {
    private static let maximumInput = 9_999
    private static let maximumInputLength = String(maximumInput).utf16.count

    var onResize: ((Int, Bool) -> Void)?
    var onToggleLock: (() -> Void)?
    var onSizeChange: (() -> Void)?
    weak var canvas: NSView?

    private let widthField = QuickShotDimensionField(title: .shotSelectionWidth)
    private let heightField = QuickShotDimensionField(title: .shotSelectionHeight)
    private let unit: NSTextField
    private let fixedSize: CGSize?
    private let multiply = NSImageView()
    private lazy var lock = QuickShotAspectLock { [weak self] in
        guard let self else { return }
        window?.makeFirstResponder(canvas)
        onToggleLock?()
    }
    private var size = CGSize.zero
    private var endingExplicitly = false

    init(fixedSize: CGSize? = nil) {
        self.fixedSize = fixedSize
        unit = NSTextField(labelWithString: String(localized: fixedSize == nil ? .shotSelectionPixels : .shotSelectionPoints))
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = NSColor(srgbRed: 0, green: 107 / 255, blue: 1, alpha: 1).cgColor
        layer?.cornerRadius = 3
        unit.font = QuickShotDimensionField.badgeFont
        unit.textColor = .white
        for field in [widthField, heightField] {
            field.isEditable = fixedSize == nil
            field.isSelectable = fixedSize == nil
            if fixedSize == nil {
                field.delegate = self
            } else {
                field.toolTip = nil
            }
        }
        if fixedSize != nil {
            multiply.image = ShotIcons.load("Close", templateSide: 12)
            multiply.contentTintColor = .white
            multiply.imageScaling = .scaleNone
            multiply.setAccessibilityElement(false)
        }
        let separator: NSView = fixedSize == nil ? lock : multiply
        for view in [widthField, separator, heightField, unit] { addSubview(view) }
        for field in [widthField, heightField] { restore(field) }
        layoutFields()
    }

    private func layoutFields() {
        let padding: CGFloat = 11
        let gap: CGFloat = 9
        let digitInset: CGFloat = 4
        let height: CGFloat = 25
        widthField.frame = CGRect(x: padding - digitInset, y: 0,
                                  width: widthField.fittedWidth(maximumLength: Self.maximumInputLength), height: height)
        let separatorX = widthField.frame.maxX - digitInset + gap
        if fixedSize == nil {
            lock.frame = CGRect(x: separatorX - 5, y: 0, width: 18, height: height)
        } else {
            multiply.frame = CGRect(x: separatorX - 2, y: (height - 12) / 2, width: 12, height: 12)
        }
        heightField.frame = CGRect(x: separatorX + 8 + gap - digitInset, y: 0,
                                   width: heightField.fittedWidth(maximumLength: Self.maximumInputLength), height: height)
        let label = unit.intrinsicContentSize
        unit.frame = CGRect(x: heightField.frame.maxX - digitInset + gap - 2,
                            y: widthField.textBaselineFromTop - unit.firstBaselineOffsetFromTop,
                            width: label.width.rounded(.up) + 4, height: label.height)
        let size = CGSize(width: unit.frame.maxX + padding - 2, height: height)
        guard size != frame.size else { return }
        setFrameSize(size)
        onSizeChange?()
    }

    required init?(coder: NSCoder) { nil }
    override var isFlipped: Bool { true }

    func update(size: CGSize, locked: Bool) {
        guard fixedSize == nil else { return }
        self.size = size
        for field in [widthField, heightField] where field.currentEditor() == nil {
            restore(field)
        }
        lock.isLocked = locked
        layoutFields()
    }

    func selectField(at windowPoint: CGPoint, beforeSelection: () -> Void = {}) -> Bool {
        guard fixedSize == nil, !isHidden else { return false }
        let point = convert(windowPoint, from: nil)
        guard let field = [widthField, heightField].first(where: { $0.frame.contains(point) }),
              field.currentEditor() == nil else { return false }
        beforeSelection()
        field.selectText(nil)
        return true
    }

    private func value(_ text: String, for field: NSTextField) -> Int? {
        guard let value = Int(text.trimmingCharacters(in: .whitespaces)), value > 0,
              value <= Self.maximumInput || value == committedValue(for: field) else { return nil }
        return value
    }

    private func committedValue(for field: NSTextField) -> Int {
        Int(field === widthField ? size.width : size.height)
    }

    private func apply(_ value: Int, to field: NSTextField) {
        guard value != committedValue(for: field) else { return }
        onResize?(value, field === widthField)
    }

    private func restore(_ field: NSTextField) {
        if let fixedSize {
            let points = field === widthField ? fixedSize.width : fixedSize.height
            let style = FloatingPointFormatStyle<CGFloat>(locale: Localization.locale)
                .grouping(.never).precision(.fractionLength(0...2))
            field.stringValue = points.formatted(style)
        } else {
            field.stringValue = String(committedValue(for: field))
        }
    }

    func controlTextDidChange(_ notification: Notification) {
        guard let field = notification.object as? NSTextField,
              let editor = field.currentEditor() as? NSTextView else { return }
        defer { layoutFields() }
        let text = editor.string
        let limit = Self.maximumInputLength
        guard !editor.hasMarkedText(), text.utf16.count > limit,
              text.allSatisfy({ $0.isASCII && $0.isNumber }) else { return }

        // Drop the overflow just before the end of what was just typed, pasted or dropped
        // (a drop leaves it selected), so input into a full field is refused instead of
        // pushing a digit off the end.
        let overflow = text.utf16.count - limit
        let caret = NSMaxRange(editor.selectedRange())
        let start = max(0, caret - overflow)
        editor.textStorage?.deleteCharacters(in: NSRange(location: start, length: overflow))
        editor.setSelectedRange(NSRange(location: start, length: 0))
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        guard let field = control as? NSTextField, !textView.hasMarkedText() else { return false }
        switch commandSelector {
        case #selector(NSResponder.insertNewline(_:)):
            submit(field, text: textView.string)
        case #selector(NSResponder.insertTab(_:)), #selector(NSResponder.insertBacktab(_:)):
            if submit(field, text: textView.string) {
                (field === widthField ? heightField : widthField).selectText(nil)
            }
        case #selector(NSResponder.cancelOperation(_:)):
            endEditing(field)
        default:
            return false
        }
        return true
    }

    @discardableResult
    private func submit(_ field: NSTextField, text: String) -> Bool {
        guard let value = value(text, for: field) else {
            HUD.shared.show(.shotSelectionInvalid)
            return false
        }
        endEditing(field)
        apply(value, to: field)
        return true
    }

    private func endEditing(_ field: NSTextField) {
        endingExplicitly = true
        window?.makeFirstResponder(canvas)
        endingExplicitly = false
        restore(field)
        layoutFields()
    }

    func controlTextDidEndEditing(_ notification: Notification) {
        guard !endingExplicitly, let field = notification.object as? NSTextField else { return }
        if let value = value(field.stringValue, for: field) { apply(value, to: field) }
        restore(field)
        layoutFields()
    }
}
