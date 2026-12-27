import Foundation

// What the panel under the menu bar icon has on it. Worked out from config and
// a few facts about the moment, with no view and no window involved, so what
// appears and what leaves with a switched-off feature is a plain question.

struct StatusPanelContent: Equatable {
    /// The window the zones would move: the one in front before the panel
    /// opened, which is never Plonk's own.
    enum Front: Equatable {
        case window(app: String)
        /// Nothing is in front, or what is has no window.
        case none
        /// An app the user told Plonk to leave alone.
        case excluded(app: String)
    }

    /// A permission that is missing, with a button to grant it.
    enum Grant: CaseIterable, Equatable { case accessibility, screenRecording }

    enum Awake: Equatable {
        case off, on
        /// Asked for, and waiting: on battery, say.
        case held
    }

    enum Tile: CaseIterable, Equatable {
        case capture, text, ruler, awake

        var feature: Feature {
            switch self {
            case .capture, .text: return .shot
            case .ruler: return .ruler
            case .awake: return .awake
            }
        }

        /// The shortcut that does the same thing. Awake has none.
        var action: HotkeyAction? {
            switch self {
            case .capture: return .captureRegion
            case .text: return .captureText
            case .ruler: return .ruler
            case .awake: return nil
            }
        }
    }

    struct ZoneSet: Equatable {
        /// As config stores it. Empty is edge snapping.
        let name: String
        let title: String
        let zones: [ZoneRect]
        let current: Bool
    }

    struct Zones: Equatable {
        let front: Front
        /// Empty on a screen that snaps to its edges.
        let zones: [ZoneRect]
        let title: String
        let sets: [ZoneSet]
    }

    struct SavedWorkspace: Equatable {
        let name: String
        let windows: Int
    }

    var grants: [Grant] = []
    /// Nil while the feature is off.
    var zones: Zones?
    var workspaces: [SavedWorkspace] = []
    var tiles: [Tile] = []
    var awake = Awake.off

    /// Nothing to show, so the click is better answered with the menu.
    var isEmpty: Bool { grants.isEmpty && zones == nil && workspaces.isEmpty && tiles.isEmpty }

    /// Whether pressing a zone would move anything.
    var canSend: Bool {
        guard let zones, case .window = zones.front else { return false }
        return !grants.contains(.accessibility)
    }

    /// Accessibility is what moves windows, so it is always worth asking for.
    /// Screen Recording only while something that photographs the screen is on.
    static func missing(accessibility: Bool, screenRecording: Bool, in config: Config) -> [Grant] {
        var missing: [Grant] = []
        if !accessibility { missing.append(.accessibility) }
        if !screenRecording, config.isEnabled(.shot) || config.isEnabled(.ruler) {
            missing.append(.screenRecording)
        }
        return missing
    }
}

extension StatusPanelContent {
    /// The panel for one screen: the one its icon was clicked on.
    init(model: AppModel, screen: Int, front: Front) {
        grants = Self.missing(
            accessibility: model.accessibilityGranted, screenRecording: model.screenRecordingGranted,
            in: model.config)
        if model.isEnabled(.zones) {
            let current = model.assignedZoneSet(onScreen: screen)
            zones = Zones(
                front: front, zones: model.zones(onScreen: screen),
                title: model.displayName(forZoneSet: current),
                // Edge snapping goes last: it is the way out of a set, not one.
                sets: (model.zoneSetNames + [""]).map {
                    ZoneSet(
                        name: $0, title: model.displayName(forZoneSet: $0),
                        zones: model.zoneSets[$0] ?? [], current: $0 == current)
                })
        }
        if model.isEnabled(.workspaces) {
            workspaces = model.workspaceNames.map {
                SavedWorkspace(name: $0, windows: model.config.workspaces[$0]?.items.count ?? 0)
            }
        }
        tiles = Tile.allCases.filter { model.isEnabled($0.feature) }
        awake = model.awakeOn ? .on : model.awakeHeld ? .held : .off
    }
}

/// One thing on the panel that can be pressed.
enum StatusPanelItem: Hashable {
    case grant(StatusPanelContent.Grant)
    case zone(Int)
    case zoneSet(String)
    case workspace(String)
    case tile(StatusPanelContent.Tile)

    /// Whether the panel is done with once this has been pressed. Another set
    /// and Awake change what the panel itself is showing, and a set is usually
    /// picked in order to send a window into it, so those two leave it open.
    var closesPanel: Bool {
        switch self {
        case .zoneSet, .tile(.awake): return false
        default: return true
        }
    }
}
