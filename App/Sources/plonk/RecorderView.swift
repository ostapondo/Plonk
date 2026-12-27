import AppKit
import Carbon.HIToolbox

/// Takes one key press and hands it back. Draws nothing but its focus ring:
/// `ShortcutField` draws the keys under it.
final class RecorderView: NSView {
    var onStart: (() -> Void)?
    var onFinish: ((Hotkey?) -> Void)?
    var onClear: (() -> Void)?
    var isEnabled = true

    private var recording = false

    override var acceptsFirstResponder: Bool { isEnabled }
    override var focusRingMaskBounds: NSRect { bounds }
    override func drawFocusRingMask() {
        NSBezierPath(roundedRect: bounds, xRadius: 5, yRadius: 5).fill()
    }

    func apply(title: String, display: String, recording: Bool) {
        self.recording = recording
        focusRingType = recording ? .none : .default
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel(title)
        setAccessibilityValue(recording ? String(localized: .shortcutPressKeys) : display)
        setAccessibilityEnabled(isEnabled)
    }

    override func accessibilityPerformPress() -> Bool {
        guard isEnabled else { return false }
        start()
        return true
    }

    private func start() {
        window?.makeFirstResponder(self)
        onStart?()
    }

    override func mouseDown(with event: NSEvent) {
        if isEnabled { start() }
    }

    override func resignFirstResponder() -> Bool {
        if recording { onFinish?(nil) }
        return true
    }

    override func keyDown(with event: NSEvent) {
        let key = Int(event.keyCode)
        guard recording else {
            // Reached with Tab, the way a button is pressed from the keyboard.
            if key == kVK_Space { start() } else { super.keyDown(with: event) }
            return
        }
        let held = event.modifierFlags.intersection([.command, .control, .option, .shift])
        if key == kVK_Escape {
            onFinish?(nil)
        } else if key == kVK_Delete || key == kVK_ForwardDelete, held.isEmpty {
            // Bare delete clears the row. Held with a modifier it is a key like
            // any other: Rectangle's own restore is ⌃⌥⌫, and an imported
            // binding the recorder will not take back is worse than none.
            onClear?()
        } else if let hotkey = Hotkey(event: event) {
            onFinish?(hotkey)
        } else {
            // A bare key would fire while typing anywhere, so it is refused
            // rather than saved and left mysteriously dead.
            NSSound.beep()
            return
        }
        window?.makeFirstResponder(nil)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard recording else { return super.performKeyEquivalent(with: event) }
        keyDown(with: event)
        return true
    }
}
