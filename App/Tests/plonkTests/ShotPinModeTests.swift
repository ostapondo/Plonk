import AppKit
import Carbon.HIToolbox
import Testing

@testable import plonk

struct ShotPinModeTests {
    @Test func oldConfigDefaultsToStaticAndCustomModeRoundTrips() throws {
        var config = try Config.decode(Data("{}".utf8))
        #expect(config.shotPinMode == .still)
        config.shotPinMode = .live
        #expect(try Config.decode(JSONEncoder().encode(config)).shotPinMode == .live)
    }

    @Test func retiredPinCommandsIgnorePreviouslyCustomizedHotkeysAndURLs() throws {
        let config = try Config.decode(
            Data(#"{"hotkeys":{"cropLive":"ctrl+option+k","cropStill":"ctrl+option+p"}}"#.utf8))
        for name in ["cropLive", "cropStill"] {
            #expect(!Config().activeHotkeys.keys.contains { $0.rawValue == name })
            #expect(!config.activeHotkeys.keys.contains { $0.rawValue == name })
        }
        for name in ["crop-live", "crop-still"] {
            let url = try #require(URL(string: "plonk://execute-action?name=\(name)"))
            #expect(URLCommand.parse(url) == .failure(.unknownAction(name)))
        }
    }

    @Test func pinShortcutUsesTypedLetterOrNonLatinKeyPosition() {
        let typed = ShotKeyCommand(keyCode: kVK_ANSI_Y, characters: "T", flags: .capsLock, repeating: false)
        let fallback = ShotKeyCommand(keyCode: kVK_ANSI_T, characters: "е", flags: [], repeating: false)
        #expect(typed == .pin && fallback == .pin)
        #expect(typed?.toolbarAction == .output(.pin))
        #expect(ShotKeyCommand(keyCode: kVK_ANSI_T, characters: "t", flags: .command, repeating: false) == nil)
        #expect(ShotKeyCommand(keyCode: kVK_ANSI_T, characters: "t", flags: [], repeating: true) == nil)
    }
}
