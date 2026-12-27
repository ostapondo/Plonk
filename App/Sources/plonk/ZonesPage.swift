import SwiftUI

// Zones: which set each screen is on, drawn; then, behind two tabs, how it all
// behaves and the keys that drive it.

struct ZonesPage: View {
    enum Tab { case behavior, shortcuts }

    @ObservedObject var model: AppModel
    @State private var tab: Tab
    @State private var chosen: Int
    @Environment(\.narrowWindow) private var narrow

    init(model: AppModel, tab: Tab = .behavior, screen: Int = 0) {
        self.model = model
        _tab = State(initialValue: tab)
        _chosen = State(initialValue: screen)
    }

    /// Clamped on read, because a display can go away while this page is open
    /// and a stale index writes an assignment for a monitor that is not there.
    private var screen: Int { chosen.clamped(to: 0...max(model.screenCount - 1, 0)) }

    /// The set on the screen, or nil for edge snapping. An unassigned screen
    /// falls back to the default set.
    private var assigned: String? {
        let name = model.assignedZoneSet(onScreen: screen)
        return name.isEmpty ? nil : name
    }

    private var subtitle: String {
        let size = model.screenDescription(screen)
        guard assigned != nil else { return size }
        return size + String(localized: .commonSeparator)
            + String(localized: .zoneSetZoneCount(model.zones(onScreen: screen).count))
    }

    var body: some View {
        PageShell(verbatim: model.displayName(forZoneSet: assigned ?? ""), subtitle: subtitle) {
            actions
        } content: {
            if !model.accessibilityGranted { PermissionNotice.accessibility }
            VStack(alignment: .leading, spacing: narrow ? 16 : 20) {
                let selection = Binding(get: { screen }, set: { chosen = $0 })
                if narrow {
                    ZoneSetMenus(model: model, screen: selection)
                } else {
                    if model.screenCount > 1 { ZoneScreenCards(model: model, screen: selection) }
                    ZoneSetStrip(model: model, screen: screen)
                }
                ZoneSetCanvas(model: model, screen: screen)
                TabBar(selection: $tab, options: [(.zonesBehavior, .behavior), (.commonShortcuts, .shortcuts)])
            }
            switch tab {
            case .behavior: ZonesTuning(model: model)
            case .shortcuts: ZonesShortcuts(model: model)
            }
        }
    }

    // MARK: - Actions

    @ViewBuilder private var actions: some View {
        // Without a set there are only two, and two always fit.
        if narrow, assigned != nil {
            MoreMenu {
                preview
                duplicate
                manage
            }
        } else {
            Group {
                preview
                duplicate
                manage
            }
            .buttonStyle(.chip)
        }
        if let assigned {
            Button(String(localized: .zoneSetEdit)) {
                model.actions?.editZoneSet(assigned, seed: nil, onScreen: screen)
            }
            .buttonStyle(.chipProminent)
        }
    }

    /// Preview answers "what is where" for the whole desk, not for the screen
    /// this page happens to be showing: every monitor draws the set it is on,
    /// and says which monitor it is.
    private var preview: some View {
        Button(String(localized: .zoneSetPreview)) {
            model.actions?.identifyScreens(selected: screen)
            model.actions?.flashZones()
        }
        .help(String(localized: .zoneSetPreviewHelp))
    }

    @ViewBuilder private var duplicate: some View {
        if let assigned {
            Button(String(localized: .zoneSetDuplicate)) {
                model.actions?.editZoneSet(
                    model.zoneSetCopyName(assigned), seed: model.zones(onScreen: screen), onScreen: screen)
            }
        }
    }

    private var manage: some View {
        Button(String(localized: .zoneSetManage)) { model.actions?.openZonePicker() }
            .help(String(localized: .zoneSetManageHelp))
    }
}

/// The keys: where a window goes on the left, everything done by number or by
/// direction on the right.
struct ZonesShortcuts: View {
    @ObservedObject var model: AppModel
    /// Whether the numbered runs start opened.
    var expanded = false

    private static let placements = [HotkeyAction.Group.halves, .quarters, .wholeScreen]
        .flatMap { HotkeyAction.owned(by: "zones", group: $0) }
    private static let numbered: [HotkeyAction] = [.unsnap, .showZones]
    private static let sets: [HotkeyAction] = [.zoneSetPalette]
    private static let displays = [HotkeyAction.Group.displays, .size]
        .flatMap { HotkeyAction.owned(by: "zones", group: $0) }
    private static let stacked: [HotkeyAction] = [.cycleZone, .cycleZoneBack]
    /// Everything on the tab, for the test that nothing was left off it.
    static let shown =
        placements + numbered + sets + displays + stacked
        + [ShortcutRun.zones, .zoneSets, .focus].flatMap(\.actions)

    var body: some View {
        Columns {
            SettingsSection(title: .zonesPresets, help: .zonesShortcutsHelp) {
                ShortcutRows(model: model, actions: Self.placements, pictured: true)
                ToggleRow(
                    title: .zonesCycleHalves,
                    detail: .zonesCycleHalvesDetail,
                    isOn: model.binding(\.presetsCycleOnRepeat))
            }
        } trailing: {
            SettingsSection(title: .zonesNumbered, help: .zonesNumberedHelp) {
                run(.zones)
                ShortcutRows(model: model, actions: Self.numbered)
            }
            SettingsSection(title: .zonesSwitching, help: .zonesSwitchingHelp) {
                run(.zoneSets)
                ShortcutRows(model: model, actions: Self.sets)
            }
            SettingsSection(title: .zonesDisplaysAndSize, help: .zonesDisplaysAndSizeHelp) {
                ShortcutRows(model: model, actions: Self.displays)
            }
            SettingsSection(title: .zonesFocus, help: .zonesFocusHelp) {
                run(.focus)
                ShortcutRows(model: model, actions: Self.stacked)
            }
        }
    }

    private func run(_ run: ShortcutRun) -> some View {
        ShortcutRunRows(model: model, run: run, pictured: true, open: expanded)
    }
}
