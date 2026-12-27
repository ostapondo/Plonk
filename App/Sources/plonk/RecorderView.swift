import AppKit
import Carbon.HIToolbox
import SwiftUI

final class RecorderView: NSView {
    var onStart: (() -> Void)?
    var onFinish: ((Hotkey?) -> Void)?
    var onClear: (() -> Void)?

    private let label = NSTextField(labelWithString: "")
    private var recording = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = 11
        label.alignment = .center
        label.font = .systemFont(ofSize: 12, weight: .medium)
        addSubview(label)
        label.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: centerXAnchor),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            widthAnchor.constraint(greaterThanOrEqualToConstant: 84),
            heightAnchor.constraint(equalToConstant: 22),
        ])
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var acceptsFirstResponder: Bool { true }

    /// Wide enough for what it is showing, and never narrower than 84 so a
    /// column of them lines up. "⌃⌥⇧⌘Space" is a legal binding and would be
    /// clipped by a fixed width.
    ///
    /// Measured once in `apply`, not on demand: SwiftUI asks for the size
    /// several times per layout pass for every field on the page, and each
    /// measurement of the label lays its text out again.
    private(set) var fittingWidth = NSSize(width: 84, height: 22)
    private var measuredText: String?

    override var intrinsicContentSize: NSSize { fittingWidth }

    func apply(display: String, recording: Bool, glass: Bool) {
        self.recording = recording
        let text = recording ? String(localized: .shortcutPressKeys) : display
        if text != measuredText {
            measuredText = text
            label.stringValue = text
            fittingWidth = NSSize(width: max(84, ceil(label.intrinsicContentSize.width) + 18), height: 22)
            invalidateIntrinsicContentSize()
        }
        label.textColor = recording ? .controlAccentColor : .labelColor
        // On Liquid Glass the capsule round this view is the field; a fill or
        // border of its own would sit as a flat pill on top of it.
        guard !glass else {
            layer?.backgroundColor = nil
            layer?.borderWidth = 0
            return
        }
        layer?.backgroundColor =
            (recording
            ? NSColor.controlAccentColor.withAlphaComponent(0.18)
            : NSColor.quaternaryLabelColor).cgColor
        // Bordered whether it is recording or not: a flat pill in a column of
        // eleven reads as a label, and nothing said it could be clicked.
        layer?.borderWidth = 1
        layer?.borderColor =
            (recording
            ? NSColor.controlAccentColor
            : NSColor.separatorColor).cgColor
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        onStart?()
    }

    override func resignFirstResponder() -> Bool {
        if recording { onFinish?(nil) }
        return true
    }

    override func keyDown(with event: NSEvent) {
        guard recording else {
            super.keyDown(with: event)
            return
        }
        let key = Int(event.keyCode)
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
