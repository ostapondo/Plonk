import Foundation
import Testing

@testable import plonk

struct HomeTests {
    @Test func takenHotkeysAreNamedTheWayTheyAreListed() {
        let names = HomePage.names(ofHotkeys: [HotkeyAction.captureRegion.rawValue, "gone"])
        #expect(
            names == "\(String(localized: HotkeyAction.captureRegion.title))\(String(localized: .commonSeparator))gone")
    }

    /// Never both the card's steps and the same request above it, and never
    /// neither.
    @Test func aMissingPermissionIsAskedForInOnePlace() {
        let model = AppModel()
        model.accessibilityGranted = false
        model.screenRecordingGranted = true
        model.apiWarning = "the API did not start"
        #expect(HomeAttention.permissions(in: model.warnings, guideVisible: true).isEmpty)
        #expect(HomeAttention.permissions(in: model.warnings, guideVisible: false).map(\.id) == ["accessibility"])
    }
}
