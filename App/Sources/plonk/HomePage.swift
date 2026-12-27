import SwiftUI

// Where the app opens: the zones the main screen has right now, the things
// people come here to press, what is switched on, and who is connected.
//
// Whatever needs doing first comes first: a broken config, a missing
// permission, the first steps. Each is there only for the person who needs it.

struct HomePage: View {
    @ObservedObject var model: AppModel

    var body: some View {
        PageScroll {
            if HomeAttention.isNeeded(model) { HomeAttention(model: model) }
            if model.rectangleFound { RectangleOffer(model: model) }
            if model.showsGettingStarted { GettingStartedCard(model: model) }
            hero
            if !actions.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    SectionHead(title: .homeQuickActions)
                    quickActions
                }
            }
            Columns {
                switches
            } trailing: {
                HomeStatus(model: model)
            }
        }
    }

    // MARK: - Hero

    /// Side by side where both halves get room, the picture under the words
    /// where they do not.
    private var hero: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 32) {
                headline.frame(minWidth: 0, idealWidth: 230, maxWidth: .infinity, alignment: .leading)
                if model.isEnabled(.zones) { board.frame(minWidth: 0, idealWidth: 240, maxWidth: .infinity) }
            }
            VStack(alignment: .leading, spacing: 24) {
                headline
                if model.isEnabled(.zones) { board }
            }
        }
    }

    private var headline: some View {
        Text(.homeHeadline)
            .font(.system(size: 36, weight: .medium))
            .kerning(-0.72)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    /// The set on the main screen, so the picture is of this Mac and not of a
    /// layout nobody chose.
    private var board: some View {
        ZoneBoard(
            zones: model.zones(onScreen: 0), screen: model.screenSize(0), height: 200, portraitHeight: 280,
            empty: .zoneSetEdgeSnapping, numeral: 40
        )
        .accessibilityHidden(true)
    }

    // MARK: - Quick actions

    private struct QuickAction: Identifiable {
        let id: String
        let title: LocalizedStringResource
        let icon: String
        let feature: Feature
        var hotkey: HotkeyAction?
        var help = ""
        let run: () -> Void
    }

    /// The ones whose feature is on: a tile for a feature that has been
    /// switched off would be a button for something the app no longer does.
    private var actions: [QuickAction] {
        [
            QuickAction(
                id: "capture", title: .shotCaptureRegion, icon: "dot.viewfinder", feature: .shot,
                hotkey: .captureRegion
            ) { model.actions?.capture(.region) },
            QuickAction(
                id: "show", title: .zonesShowZones, icon: "rectangle.split.2x1", feature: .zones, hotkey: .showZones
            ) { model.actions?.flashZones() },
            QuickAction(id: "edit", title: .homeEditZones, icon: "pencil", feature: .zones) {
                model.actions?.openZonePicker()
            },
            QuickAction(
                id: "awake", title: Self.awakeTitle(held: model.awakeHeld, on: model.awakeOn),
                icon: "waveform.path.ecg",
                feature: .awake,
                help: model.awakeHeld && !model.awakeOn ? String(localized: model.awakeStatus) : ""
            ) { model.actions?.setAwake(!model.awakeHeld) },
        ].filter { model.isEnabled($0.feature) }
    }

    /// Asked for and running are two things, and the menu panel has a word for
    /// the first without the second.
    static func awakeTitle(held: Bool, on: Bool) -> LocalizedStringResource {
        guard held else { return .homeKeepAwake }
        return on ? .homeAwakeOn : .menuOnHold
    }

    /// One row, or two to a row where the names would not fit in one.
    private var quickActions: some View {
        let actions = actions
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { ForEach(actions) { tile($0) } }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 2), spacing: 8) {
                ForEach(actions) { tile($0) }
            }
        }
    }

    private func tile(_ action: QuickAction) -> some View {
        Button(action: action.run) {
            HStack(spacing: 8) {
                Image(systemName: action.icon)
                    .font(.system(size: 14))
                    .muted()
                    .frame(width: 18)
                    .accessibilityHidden(true)
                Text(action.title).font(.system(size: 13)).lineLimit(1).fixedSize()
                Spacer(minLength: 8)
                if let hotkey = action.hotkey { KeyCaps(parts: model.hotkeyParts[hotkey.rawValue] ?? []) }
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .cardControl()
            .contentShape(
                [.interaction, .focusEffect], RoundedRectangle(cornerRadius: Ink.radius, style: .continuous))
        }
        .buttonStyle(.plain)
        .help(action.help)
    }

    // MARK: - Switches

    // Only what can be turned on and off, and only for features that are on: a
    // switch for a thing the app is not doing would be a switch that lies.
    private var switches: some View {
        SettingsSection(title: .homeWhatIsOn) {
            ToggleRow(
                title: .homeHotkeys, detail: .homeHotkeysDetail,
                notice: model.unavailableHotkeys.isEmpty
                    ? nil : .warning(.homeHotkeysTaken(Self.names(ofHotkeys: model.unavailableHotkeys))),
                isOn: model.binding(\.hotkeysEnabled))
            if model.isEnabled(.zones) {
                ToggleRow(
                    title: .homeDragToSnap, detail: .homeDragToSnapDetail, isOn: model.binding(\.dragSnapEnabled))
            }
            if model.isEnabled(.awake) {
                ToggleRow(
                    title: .homeKeepAwake, detail: .homeKeepAwakeDetail,
                    notice: model.awakeHeld && !model.awakeOn ? .info(.homeKeepAwakePaused) : nil,
                    isOn: model.binding(\.awakeHeld, set: { $0.setAwake($1) }))
            }
            ToggleRow(
                title: .homeLaunchAtLogin, detail: .homeLaunchAtLoginDetail,
                isOn: model.binding(\.loginItemRegistered, set: { $0.update(\.launchAtLogin, to: $1) }))
        }
    }

    /// The names people know the shortcuts by, from the ids the hotkey manager
    /// reports.
    static func names(ofHotkeys ids: [String]) -> String {
        ids.map { id in HotkeyAction(rawValue: id).map { String(localized: $0.title) } ?? id }
            .joined(separator: String(localized: .commonSeparator))
    }
}
