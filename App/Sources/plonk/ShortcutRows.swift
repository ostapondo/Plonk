import SwiftUI

/// The rows that show and change shortcuts, for the section of whichever page
/// owns the actions. Each one is a row of that section:
///
///     SettingsSection(title: .commonShortcuts) {
///         ShortcutRows(model: model, actions: HotkeyAction.owned(by: "shot"))
///     }
struct ShortcutRows: View {
    @ObservedObject var model: AppModel
    let actions: [HotkeyAction]
    /// Draws where the window lands in front of the name, for the actions that
    /// place one. A shape is quicker to recognise than "Bottom left" is to read.
    var pictured = false
    @State private var recording: HotkeyAction?

    var body: some View {
        ForEach(actions) { row($0) }
    }

    private func row(_ action: HotkeyAction) -> some View {
        let name = name(action)
        return HStack(spacing: 10) {
            if pictured { picture(action) }
            Text(name).font(.system(size: 13)).lineLimit(2)
            Spacer(minLength: 12)
            if model.unavailableHotkeys.contains(action.rawValue) { TakenMark() }
            ShortcutField(
                title: name,
                parts: model.hotkeyParts[action.rawValue] ?? [],
                display: model.hotkeyDisplays[action.rawValue] ?? String(localized: .shortcutUnbound),
                isRecording: recording == action,
                onStart: { recording = action },
                onFinish: { hotkey in
                    recording = nil
                    if let hotkey { model.actions?.setHotkey(action, to: hotkey) }
                },
                onClear: {
                    recording = nil
                    model.actions?.clearHotkey(action)
                }
            )
        }
        .frame(minHeight: 38)
        .disabled(!model.config.hotkeysEnabled)
    }

    /// A zone set shortcut carries the name of the set that is at that place in
    /// the list today, because that is what pressing it applies. "Zone set 3"
    /// is only the fallback for a place the list does not reach.
    private func name(_ action: HotkeyAction) -> String {
        if let set = zoneSet(action) { return set.name }
        if let named = zoneName(action) { return String(localized: .shortcutZoneNamed(named.number, named.name)) }
        return String(localized: action.title)
    }

    /// Only for an action that ends in a placement. Any other would need a
    /// symbol, which says less than the name beside it.
    @ViewBuilder private func picture(_ action: HotkeyAction) -> some View {
        if let frac = action.preset?.frac {
            PlacementPicture(zones: [ZoneRect(frac.x, frac.y, frac.w, frac.h)], target: 0)
        } else if let number = action.zoneNumber {
            // The set on the main screen. A number it has no zone for draws the
            // others alone, which is what pressing it does.
            PlacementPicture(zones: model.zones(onScreen: 0), target: number - 1)
        } else if action.layoutNumber != nil {
            PlacementPicture(zones: zoneSet(action)?.zones ?? [])
        }
    }

    /// The set a zone-set shortcut applies today, by its place in the list.
    /// Nil for every other action, and for a place the list does not reach.
    private func zoneSet(_ action: HotkeyAction) -> (name: String, zones: [ZoneRect])? {
        guard let number = action.layoutNumber else { return nil }
        let names = model.zoneSetNames
        guard names.indices.contains(number - 1) else { return nil }
        let name = names[number - 1]
        return (model.displayName(forZoneSet: name), model.zoneSets[name] ?? [])
    }

    /// The name a numbered zone has, so the row can say "Zone 3 · chat"
    /// rather than leaving the reader to count. The key lands on the front
    /// window's screen, which a settings page cannot know, so a name is only
    /// printed when every screen's set gives that number the same one.
    private func zoneName(_ action: HotkeyAction) -> (number: Int, name: String)? {
        guard let number = action.zoneNumber else { return nil }
        let names = (0..<max(model.screenCount, 1)).map { screen -> String? in
            let zones = model.zones(onScreen: screen)
            return zones.indices.contains(number - 1) ? zones[number - 1].name : nil
        }
        guard let name = names.first ?? nil, names.allSatisfy({ $0 == name }) else { return nil }
        return (number, name)
    }
}
