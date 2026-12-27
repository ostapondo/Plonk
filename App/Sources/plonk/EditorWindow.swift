import AppKit
import Carbon.HIToolbox

final class EditorWindow: NSWindow {
    var onEscape: (() -> Void)?
    override var canBecomeKey: Bool { true }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if let editor = firstResponder as? InputFieldEditor,
            event.keyCode == kVK_Return || event.keyCode == kVK_ANSI_KeypadEnter,
            event.modifierFlags.intersection([.command, .control, .option, .shift]).isEmpty
        {
            // Give the input method and field Return before the form's default button.
            editor.keyDown(with: event)
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == kVK_Escape {
            onEscape?()
        } else {
            super.keyDown(with: event)
        }
    }
}
