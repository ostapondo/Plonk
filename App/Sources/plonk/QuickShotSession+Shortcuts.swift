import AppKit

extension QuickShotSession {
    func handleShortcut(_ event: NSEvent) -> Bool {
        if let scrolling {
            return scrolling.handleKey(event)
        }
        guard let window = windows.first(where: \.isKeyWindow), let command = window.shortcut(for: event) else {
            return false
        }
        if delivery.isPinPending && command != .cancel { return true }
        if command == .pin && (delivery.pinMode == nil || !window.canvas.hasSelection) { return false }
        switch command {
        case .toggleScrolling: return false
        case .selectDisplay:
            if NSEvent.pressedMouseButtons & 1 == 0, let target = windowUnderPointer {
                selectEntireDisplay(in: target)
                magnifier.update(at: NSEvent.mouseLocation)
            }
        case .restoreRegion:
            // Only from an empty start, as the hint offers it: never over a selection.
            guard isWaitingForSelection, NSEvent.pressedMouseButtons & 1 == 0,
                  let target = windows.first(where: { $0.restorableRegion != nil }) else { break }
            target.canvas.select(target.restorableRegion)
            guard onClose != nil else { break }
            focus(target)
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
