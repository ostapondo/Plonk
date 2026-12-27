import SwiftUI

/// The set a screen is on, with the keys that send a window to each zone.
struct ZoneSetCanvas: View {
    @ObservedObject var model: AppModel
    let screen: Int
    @Environment(\.narrowWindow) private var narrow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var zones: [ZoneRect] { model.zones(onScreen: screen) }
    /// The gap the set on this screen keeps, in points on the real screen.
    private var gap: Double { model.config.zoneGap(forSet: model.assignedZoneSet(onScreen: screen)) }

    var body: some View {
        ZoneBoard(
            zones: zones, screen: model.screenSize(screen), height: narrow ? 296 : 248,
            empty: .zoneSetEdgeHint, gap: gap, keys: keys, help: help
        )
        .animation(reduceMotion ? nil : .timingCurve(0.22, 1, 0.36, 1, duration: 0.32), value: zones)
    }

    /// What is bound to the zone now. Nothing while shortcuts are off, when
    /// pressing them does nothing.
    private func keys(_ number: Int) -> [String] {
        guard model.config.hotkeysEnabled, let action = HotkeyAction(rawValue: "zone\(number)") else { return [] }
        return model.hotkeyParts[action.rawValue] ?? []
    }

    /// The zone by the numbers an agent addresses it with, and the space a
    /// window in it keeps.
    private func help(_ number: Int, _ zone: ZoneRect) -> String {
        let title = zone.name.map { String(localized: .shortcutZoneNamed(number, $0)) }
        return String(
            localized: .zoneSetZoneFacts(
                title ?? String(localized: .shortcutZone(number)), ZoneDrawing.fraction(zone), Int(gap)))
    }
}
