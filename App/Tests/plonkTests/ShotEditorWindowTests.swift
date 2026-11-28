import AppKit
import Carbon.HIToolbox
import Testing
@testable import plonk

@MainActor
struct ShotEditorWindowTests {
    @Test(arguments: [
        NSEvent.ModifierFlags.command,
        [],
        [.command, .shift],
        [.command, .option],
        [.command, .control],
    ])
    func onlyCommandWRequestsWindowClose(_ modifiers: NSEvent.ModifierFlags) throws {
        _ = NSApplication.shared
        let window = ShotEditorWindow(contentRect: CGRect(x: 0, y: 0, width: 320, height: 240),
                                      styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let delegate = CloseObserver()
        window.delegate = delegate
        let event = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: modifiers,
                                                  timestamp: 0, windowNumber: window.windowNumber, context: nil,
                                                  characters: "w", charactersIgnoringModifiers: "w",
                                                  isARepeat: false, keyCode: UInt16(kVK_ANSI_W)))

        let shouldClose = modifiers == .command
        #expect(window.performKeyEquivalent(with: event) == shouldClose)
        #expect(delegate.didClose == shouldClose)
    }

    private final class CloseObserver: NSObject, NSWindowDelegate {
        private(set) var didClose = false

        func windowWillClose(_ notification: Notification) {
            didClose = true
        }
    }
}
