import AppKit

final class InputFieldEditor: NSTextView {
    weak var field: InputField?
    private var preCompositionSelection: NSRange?
    private var updatingComposition = false
    private(set) var isHandlingMarkedKey = false

    override func shouldChangeText(in affectedCharRange: NSRange, replacementString: String?) -> Bool {
        if let replacementString, !acceptsReplacement(replacementString, in: affectedCharRange) { return false }
        return super.shouldChangeText(in: affectedCharRange, replacementString: replacementString)
    }

    override func readSelection(from pboard: NSPasteboard, type: NSPasteboard.PasteboardType) -> Bool {
        // A single-line cell filters line separators from pasted text before shouldChangeText.
        if let text = pboard.string(forType: .string), !acceptsReplacement(text, in: selectedRange()) { return false }
        return super.readSelection(from: pboard, type: type)
    }

    private func acceptsReplacement(_ replacement: String, in range: NSRange) -> Bool {
        guard let field, preCompositionSelection == nil else { return true }
        let proposed = (string as NSString).replacingCharacters(in: range, with: replacement)
        return field.normalize(proposed) != nil
    }

    override func didChangeText() {
        super.didChangeText()
        if preCompositionSelection == nil { acceptText(orRestore: selectedRange()) }
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53, hasMarkedText() {
            field?.onEvent(.cancelled)
            return
        }
        isHandlingMarkedKey = hasMarkedText()
        defer { isHandlingMarkedKey = false }
        if !isHandlingMarkedKey, let field, field.handlesVerticalArrows,
            let amount = NumberInputStep.amount(for: event)
        {
            field.onEvent(.stepped(amount))
            return
        }
        super.keyDown(with: event)
    }

    override func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
        if preCompositionSelection == nil {
            preCompositionSelection = self.selectedRange()
            field?.onEvent(.compositionStarted)
        }
        updateComposition {
            super.setMarkedText(string, selectedRange: selectedRange, replacementRange: replacementRange)
        }
    }

    override func insertText(_ insertString: Any, replacementRange: NSRange) {
        updateComposition { super.insertText(insertString, replacementRange: replacementRange) }
    }

    override func unmarkText() {
        updateComposition { super.unmarkText() }
    }

    private func updateComposition(_ update: () -> Void) {
        guard !updatingComposition else {
            update()
            return
        }
        updatingComposition = true
        update()
        updatingComposition = false
        if let selection = preCompositionSelection, !hasMarkedText() {
            preCompositionSelection = nil
            acceptText(orRestore: selection)
        }
    }

    private func acceptText(orRestore selection: NSRange) {
        guard let field else { return }
        guard let normalized = field.normalize(string) else {
            replaceText(with: field.acceptedText, selection: selection)
            return
        }
        // All digit substitutions have the same UTF-16 length, so the selection can stay put.
        replaceText(with: normalized, selection: selectedRange())
        field.editorChanged(to: normalized)
    }

    func synchronize(with text: String) {
        if preCompositionSelection != nil {
            updatingComposition = true
            inputContext?.discardMarkedText()
            super.unmarkText()
            updatingComposition = false
            preCompositionSelection = nil
        }
        replaceText(with: text, selection: NSRange(location: text.utf16.count, length: 0))
    }

    func finishForBlur() {
        if let field, preCompositionSelection != nil { synchronize(with: field.acceptedText) }
    }

    private func replaceText(with text: String, selection: NSRange) {
        guard string != text else { return }
        textStorage?.replaceCharacters(in: NSRange(location: 0, length: string.utf16.count), with: text)
        setSelectedRange(selection)
    }
}
