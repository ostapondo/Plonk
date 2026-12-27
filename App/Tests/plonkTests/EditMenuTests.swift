import AppKit
import Testing

@testable import plonk

struct EditMenuTests {
    @Test func commandWClosesTheKeyWindowThroughTheMenu() throws {
        let close = try #require(EditMenu.items().first { $0.action == #selector(NSWindow.performClose(_:)) })
        #expect(close.keyEquivalent == "w")
        #expect(close.keyEquivalentModifierMask == .command)
        #expect(close.target == nil)
    }
}
