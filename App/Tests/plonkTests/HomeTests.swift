import Foundation
import Testing

@testable import plonk

struct HomeTests {
    private func zone(_ x: Double, _ w: Double) -> ZoneRect { ZoneRect(x, 0, w, 1) }

    @Test func theRulerMarksEveryColumnEdgeOnce() {
        let zones = [
            ZoneRect(0, 0, 0.6, 1), ZoneRect(0.6, 0, 0.4, 0.5),
            ZoneRect(0.6, 0.5, 0.4, 0.5),
        ]
        #expect(HomeBoard.ticks(zones: zones, width: 5120).map(\.point) == [0, 3072, 5120])
    }

    /// Edges too close to print side by side lose the one in the middle, never
    /// an end.
    @Test func crowdedEdgesAreLeftOut() {
        let zones = [zone(0, 0.05), zone(0.05, 0.45), zone(0.5, 0.05), zone(0.55, 0.4), zone(0.95, 0.05)]
        #expect(HomeBoard.ticks(zones: zones, width: 1000).map(\.point) == [0, 500, 1000])
    }

    @Test func edgeSnappingHasNoRuler() {
        #expect(HomeBoard.ticks(zones: [], width: 5120).isEmpty)
        #expect(HomeBoard.ticks(zones: [zone(0, 1)], width: 0).isEmpty)
    }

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
