import AppKit
import Testing

@testable import plonk

@Suite struct StatusIconTests {
    private func state(
        awake: Bool = false, wanted: Bool = false, lid: Bool = false, update: Bool = false, permission: Bool = false
    ) -> StatusIconState {
        StatusIconState(
            awake: awake, wanted: wanted, lidClosed: lid, updateReady: update, permissionMissing: permission)
    }

    @Test func theCubeSaysWhatTheMacIsDoing() {
        #expect(state().cube == .ready)
        #expect(state(wanted: true).cube == .held)
        #expect(state(awake: true, wanted: true).cube == .awake)
        #expect(state(lid: true).cube == .lidClosed)
        #expect(state(awake: true, wanted: true, lid: true).cube == .lidClosed)
    }

    @Test func aMissingPermissionOutranksAnUpdate() {
        #expect(state().badge == nil)
        #expect(state(update: true).badge == .update)
        #expect(state(update: true, permission: true).badge == .permission)
        #expect(state(awake: true, update: true).cube == .awake)
    }

    @Test func onlyTheUncolouredCubesAreInkedByTheMenuBar() {
        #expect(StatusIcon.image(for: .ready).isTemplate)
        #expect(StatusIcon.image(for: .held).isTemplate)
        #expect(!StatusIcon.image(for: .awake).isTemplate)
        #expect(!StatusIcon.image(for: .lidClosed).isTemplate)
    }

    @Test func rightAndControlClicksOpenTheMenu() {
        #expect(StatusMenuController.opensMenu(.rightMouseUp, control: false))
        #expect(StatusMenuController.opensMenu(.leftMouseUp, control: true))
        #expect(!StatusMenuController.opensMenu(.leftMouseUp, control: false))
        #expect(!StatusMenuController.opensMenu(nil, control: false))
    }

    @Test func theFrontAppIsNeverPlonk() {
        func choose(_ front: String?, _ last: String?, running: Bool = true) -> String? {
            FrontApp.choose(front: front, last: last, isOwn: { $0 == "Plonk" }, isRunning: { _ in running })
        }
        #expect(choose("Xcode", "Safari") == "Xcode")
        #expect(choose("Plonk", "Safari") == "Safari")
        #expect(choose("Plonk", "Safari", running: false) == nil)
        #expect(choose("Plonk", nil) == nil)
    }
}
