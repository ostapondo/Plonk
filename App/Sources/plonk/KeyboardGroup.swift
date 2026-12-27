import Foundation

/// How the Keyboard page files the shortcuts of every module: which headings,
/// in which column, and what is under each.
struct KeyboardGroup: Identifiable {
    enum Row {
        case action(HotkeyAction)
        case run(ShortcutRun)

        var actions: [HotkeyAction] {
            switch self {
            case .action(let action): [action]
            case .run(let run): run.actions
            }
        }
    }

    let id: String
    let title: LocalizedStringResource
    let rows: [Row]

    private init(_ id: String, _ title: LocalizedStringResource, _ rows: [Row]) {
        self.id = id
        self.title = title
        self.rows = rows
    }

    private init(_ id: String, _ title: LocalizedStringResource, _ actions: [HotkeyAction]) {
        self.init(id, title, actions.map(Row.action))
    }

    /// The two that belong to the app itself, beside the switch over all of it.
    static let general: [HotkeyAction] = [.shortcutGuide, .commandPalette]

    private static let leading = [
        KeyboardGroup("halves", .shortcutGroupHalves, [.leftHalf, .rightHalf, .topHalf, .bottomHalf]),
        KeyboardGroup("wholeScreen", .shortcutGroupWholeScreen, [.maximize, .center]),
        KeyboardGroup(
            "numberedZones", .shortcutGroupNumberedZones, [.run(.zones), .action(.unsnap), .action(.showZones)]),
        KeyboardGroup(
            "focus", .shortcutGroupFocus, [.run(.focus), .action(.cycleZone), .action(.cycleZoneBack)]),
    ]

    private static let trailing = [
        KeyboardGroup("quarters", .shortcutGroupQuarters, [.topLeft, .topRight, .bottomLeft, .bottomRight]),
        KeyboardGroup("displays", .zonesDisplaysAndSize, [.nextDisplay, .previousDisplay, .larger, .smaller]),
        KeyboardGroup("zoneSets", .shortcutGroupZoneSets, [.run(.zoneSets), .action(.zoneSetPalette)]),
        KeyboardGroup(
            "capture", .keysCaptureAndPointer,
            [.captureRegion, .captureText, .ruler, .findCursor, .jumpCursor, .voice]),
    ]

    /// The columns with everything that is off left out. A feature that is off
    /// keeps its bindings but not its rows. One column when the other would be
    /// empty.
    static func columns(showing isOn: (Feature) -> Bool) -> [[KeyboardGroup]] {
        [leading, trailing]
            .map { column in
                column.compactMap { section in
                    let rows = section.rows.filter { row in
                        row.actions.allSatisfy { Feature.owning($0).map(isOn) ?? true }
                    }
                    return rows.isEmpty ? nil : KeyboardGroup(section.id, section.title, rows)
                }
            }
            .filter { !$0.isEmpty }
    }
}
