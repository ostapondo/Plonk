import AppKit

extension QuickShotSession {
    func handleShortcut(_ event: NSEvent) -> Bool {
        if let scrolling {
            return scrolling.handleKey(event)
        }
        // Typing in another Plonk window, such as a Settings field or the Save As sheet, stays there.
        if let typed = event.window, !windows.contains(where: { $0 === typed }), typed.firstResponder is NSTextView {
            return false
        }
        let recipient =
            event.window.flatMap { target in
                windows.first { $0 === target || $0.attachedSheet === target }
            } ?? windows.first(where: { $0.isKeyWindow || $0.attachedSheet?.isKeyWindow == true })
            ?? windows.first(where: \.canvas.hasSelection) ?? windowUnderPointer ?? windows.first
        guard let window = recipient, let command = window.shortcut(for: event) else { return false }
        if (delivery.isPinPending || windowCapture != nil || extending) && command != .cancel { return true }
        if command == .pin && (window.canvas.pinMode == nil || !window.canvas.hasSelection) { return false }
        switch command {
        case .toggleScrolling: return false
        case .selectDisplay:
            if NSEvent.pressedMouseButtons & 1 == 0, let target = windowUnderPointer {
                selectEntireDisplay(in: target)
                magnifier.update(at: NSEvent.mouseLocation)
            }
        case .restoreRegion:
            // Only from an empty start, as the hint offers it: never over a selection.
            guard selectionMode.keepsRegion, isWaitingForSelection, NSEvent.pressedMouseButtons & 1 == 0,
                let target = windows.first(where: { $0.restorableRegion != nil })
            else { break }
            target.canvas.select(target.restorableRegion)
            guard onClose != nil else { break }
            target.focusCanvas()
            magnifier.update(at: NSEvent.mouseLocation)
        case .copyColor:
            // Copying ends the capture, so it must not throw away marks drawn on a selection.
            if delivery.allowsColorCopy, let hex = magnifier.hex, !windows.contains(where: \.canvas.hasMarks) {
                NSPasteboard.general.replaceContents(with: hex)
                close(restoreFocus: true)
                HUD.shared.show(.hudCopied(hex))
            }
        case .zoomMagnifier(let increasing): magnifier.zoom(increasing: increasing)
        case .cancel:
            window.canvas.handle(command)
        default:
            guard !window.canvas.isTrackingPointer else { break }
            let target = windows.first { $0.canvas.hasSelection } ?? window
            target.canvas.handle(command)
        }
        return true
    }
}
