import AppKit
import Carbon.HIToolbox
import Testing
@testable import plonk

struct ShotKeyCommandTests {
    private func command(_ code: Int, _ characters: String?, _ flags: NSEvent.ModifierFlags,
                         repeating: Bool = false) -> ShotKeyCommand? {
        ShotKeyCommand(keyCode: code, characters: characters, flags: flags, repeating: repeating)
    }

    @Test func escapeCancels() {
        #expect(command(kVK_Escape, nil, .shift) == .cancel)
        #expect(command(kVK_Escape, "\u{1B}", []) == .cancel)
    }

    @Test func spaceOnlyTogglesScrollingOnItsFirstUnmodifiedPress() {
        #expect(command(kVK_Space, " ", []) == .toggleScrolling)
        #expect(command(kVK_Space, " ", [], repeating: true) == nil)
        #expect(command(kVK_Space, " ", .command) == nil)
        #expect(ShotKeyCommand.toggleScrolling.toolbarAction == nil)
    }

    @Test(arguments: [kVK_Return, kVK_ANSI_KeypadEnter]) func returnCopies(_ code: Int) {
        #expect(command(code, "\r", .numericPad) == .copy)
    }

    @Test func commandSSavesWithCapsLock() {
        #expect(command(kVK_ANSI_S, "s", [.command, .capsLock]) == .save)
    }

    @Test func commandZUndoes() {
        #expect(command(kVK_ANSI_Z, "z", .command) == .undo)
    }

    @Test func addingShiftToCommandZRedoes() {
        #expect(command(kVK_ANSI_Z, "Z", [.command, .shift]) == .redo)
    }

    @Test func withoutCharactersTheKeyPositionDecides() {
        #expect(command(kVK_ANSI_S, nil, .command) == .save)
        #expect(command(kVK_ANSI_Z, "", [.command, .shift]) == .redo)
    }

    @Test func azertyUndoFollowsTheLetterZ() {
        #expect(command(kVK_ANSI_W, "z", .command) == .undo)
        #expect(command(kVK_ANSI_Z, "w", .command) == nil)
    }

    @Test func dvorakSaveFollowsTheLetterS() {
        #expect(command(kVK_ANSI_Semicolon, "s", .command) == .save)
        #expect(command(kVK_ANSI_S, "o", .command) == nil)
    }

    @Test func selectDisplayFollowsTheLetterF() {
        #expect(command(kVK_ANSI_Y, "f", []) == .selectDisplay)
        #expect(command(kVK_ANSI_F, "u", []) == nil)
        #expect(command(kVK_ANSI_F, nil, []) == .selectDisplay)
        #expect(command(kVK_ANSI_Y, "f", .shift) == nil)
    }

    @Test func copyColorFollowsTheLetterC() {
        #expect(command(kVK_ANSI_C, "c", []) == .copyColor)
        #expect(command(kVK_ANSI_C, "с", []) == .copyColor)
        #expect(command(kVK_ANSI_C, "c", .command) == nil)
    }

    @Test func plusAndMinusZoomTheMagnifier() {
        #expect(command(kVK_ANSI_Equal, "=", []) == .zoomMagnifier(increasing: true))
        #expect(command(kVK_ANSI_Equal, "+", .shift) == .zoomMagnifier(increasing: true))
        #expect(command(kVK_ANSI_Minus, "-", []) == .zoomMagnifier(increasing: false))
        #expect(command(kVK_ANSI_Minus, "-", .command) == nil)
    }

    @Test func onlyToolbarKeysMapToAToolbarAction() {
        #expect(ShotKeyCommand.copy.toolbarAction == .output(.copy))
        #expect(ShotKeyCommand.save.toolbarAction == .output(.save))
        #expect(ShotKeyCommand.cancel.toolbarAction == .cancel)
        #expect(ShotKeyCommand.selectDisplay.toolbarAction == nil)
        #expect(ShotKeyCommand.copyColor.toolbarAction == nil)
        #expect(ShotKeyCommand.zoomMagnifier(increasing: true).toolbarAction == nil)
    }

    @Test func nonLatinLayoutFallsBackToTheKeyPosition() {
        #expect(command(kVK_ANSI_Z, "я", .command) == .undo)
        #expect(command(kVK_ANSI_Z, "Я", [.command, .shift]) == .redo)
        #expect(command(kVK_ANSI_S, "і", .command) == .save)
    }

    @Test func eightHasNoScreenshotCommand() {
        #expect(command(kVK_ANSI_8, "8", []) == nil)
        #expect(command(kVK_ANSI_8, nil, []) == nil)
        #expect(command(kVK_ANSI_Keypad8, "8", .numericPad) == nil)
    }

    @Test func scrollingCaptureFollowsTheTypedLetter() {
        #expect(command(kVK_ANSI_S, "s", []) == .scroll)
        #expect(command(kVK_ANSI_Semicolon, "S", .capsLock) == .scroll)
        #expect(command(kVK_ANSI_S, "ы", []) == .scroll)
        #expect(command(kVK_ANSI_S, "o", []) == nil)
        #expect(command(kVK_ANSI_S, "S", .shift) == nil)
        #expect(command(kVK_ANSI_S, "s", [], repeating: true) == nil)
        #expect(ShotKeyCommand.scroll.toolbarAction == .scroll)
    }

    @Test func restoreRegionFollowsTheTypedLetter() {
        #expect(command(kVK_ANSI_R, "r", []) == .restoreRegion)
        #expect(command(kVK_ANSI_P, "R", .capsLock) == .restoreRegion)
        #expect(command(kVK_ANSI_R, "к", []) == .restoreRegion)
        #expect(command(kVK_ANSI_R, "p", []) == nil)
    }

    @Test(arguments: [NSEvent.ModifierFlags.command, .shift, .option, .control])
    func modifiedRestoreIsLeftToAppKit(_ flags: NSEvent.ModifierFlags) {
        #expect(command(kVK_ANSI_R, "r", flags) == nil)
    }

    @Test func holdingRestoreDoesNotRepeatIt() {
        #expect(command(kVK_ANSI_R, "r", [], repeating: true) == nil)
    }

    @Test func unmodifiedFSelectsTheDisplay() {
        #expect(command(kVK_ANSI_F, "f", []) == .selectDisplay)
        #expect(command(kVK_ANSI_F, "f", .command) == nil)
    }

    @Test func otherModifierCombinationsAreLeftToAppKit() {
        #expect(command(kVK_ANSI_S, "s", [.command, .option]) == nil)
    }

    @Test func holdingReturnDoesNotRepeatCopy() {
        #expect(command(kVK_Return, "\r", [], repeating: true) == nil)
    }

    @Test func holdingCommandZDoesNotRepeatUndo() {
        #expect(command(kVK_ANSI_Z, "z", .command, repeating: true) == nil)
    }
}
