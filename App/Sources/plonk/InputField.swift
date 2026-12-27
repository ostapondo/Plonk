import AppKit

final class InputField: NSTextField, NSTextFieldDelegate {
    enum Event: Equatable {
        case changed(String)
        case compositionStarted, confirmed, blurred, cancelled
        case stepped(Int)
    }

    private(set) lazy var editor: InputFieldEditor = {
        let editor = InputFieldEditor(frame: .zero)
        editor.field = self
        editor.isFieldEditor = true
        editor.isRichText = false
        return editor
    }()
    private(set) var acceptedText = ""
    private var unit: String?
    private var revision: Int?
    var normalize: (String) -> String? = { $0 }
    var onEvent: (Event) -> Void = { _ in }
    var handlesVerticalArrows = false

    /// `quiet` drops the bezel, for a value read more often than it is edited.
    init(quiet: Bool = false) {
        super.init(frame: .zero)
        let inputCell = Cell(textCell: "")
        inputCell.usesSingleLineMode = true
        cell = inputCell
        isEditable = true
        isSelectable = true
        isBezeled = true
        bezelStyle = .roundedBezel
        controlSize = .small
        alignment = .right
        font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        if quiet {
            isBezeled = false
            isBordered = false
            drawsBackground = false
            textColor = NSColor(Ink.text)
            font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        }
        delegate = self
    }

    required init?(coder: NSCoder) { nil }

    func configure(text: String, title: String, unit: String?, revision: Int) {
        setAccessibilityLabel(title)
        self.unit = unit
        let reset = self.revision != revision
        self.revision = revision
        guard reset || acceptedText != text else { return }
        acceptedText = text
        if let editor = currentEditor() as? InputFieldEditor {
            editor.synchronize(with: text)
        } else {
            stringValue = text
        }
    }

    override func accessibilityValue() -> String? {
        if let unit { return String(localized: .numberInputWithUnit(acceptedText, unit)) }
        return acceptedText
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if let window {
            NotificationCenter.default.removeObserver(self, name: NSWindow.didResignKeyNotification, object: window)
        }
        super.viewWillMove(toWindow: newWindow)
        if let newWindow {
            NotificationCenter.default.addObserver(
                self, selector: #selector(windowResignedKey),
                name: NSWindow.didResignKeyNotification, object: newWindow)
        }
    }

    @objc private func windowResignedKey() {
        guard currentEditor() != nil else { return }
        editor.finishForBlur()
        onEvent(.blurred)
    }

    func controlTextDidEndEditing(_ notification: Notification) {
        editor.finishForBlur()
        stringValue = acceptedText
        onEvent(.blurred)
    }

    func editorChanged(to text: String) {
        guard acceptedText != text else { return }
        acceptedText = text
        onEvent(.changed(text))
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
        if command == #selector(NSResponder.cancelOperation(_:)), !editor.isHandlingMarkedKey {
            onEvent(.cancelled)
            return true
        }
        guard !textView.hasMarkedText() else { return false }
        switch command {
        case #selector(NSResponder.insertNewline(_:)):
            if !editor.isHandlingMarkedKey { onEvent(.confirmed) }
        default: return false
        }
        return true
    }

    private final class Cell: NSTextFieldCell {
        override func fieldEditor(for controlView: NSView) -> NSTextView? {
            (controlView as? InputField)?.editor
        }
    }
}
