import SwiftUI

/// The rows that show and change shortcuts, for the section of whichever page
/// owns the actions. Each one is a row of that section:
///
///     SettingsSection(title: .commonShortcuts) {
///         ShortcutRows(model: model, actions: HotkeyAction.owned(by: "shot"))
///     }
///
/// The picture shows where the window lands, because a shape is quicker to
/// recognise than "Bottom Left" is to read.
struct ShortcutRows: View {
    @ObservedObject var model: AppModel
    let actions: [HotkeyAction]
    @State private var recording: HotkeyAction?

    var body: some View {
        ForEach(actions) { row($0) }
    }

    private func row(_ action: HotkeyAction) -> some View {
        let name = name(action)
        return HStack(spacing: 10) {
            thumbnail(action)
            Text(name).font(.system(size: 13)).lineLimit(2)
            Spacer(minLength: 12)
            if model.unavailableHotkeys.contains(action.rawValue) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 12))
                    .foregroundStyle(Ink.warning)
                    .help(String(localized: .shortcutAlreadyTaken))
                    .accessibilityLabel(Text(.shortcutAlreadyTaken))
            }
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

    /// A screen with the target area filled in, same language as the drag
    /// overlay.
    ///
    /// A numbered zone draws the set that is actually on the main screen, the
    /// target filled and the rest outlined round it, because "Zone 5" names
    /// nothing on its own — the picture is the only thing on the row that says
    /// where the window lands. A number the set has no zone for draws an empty
    /// screen, which is exactly what pressing it does.
    private func thumbnail(_ action: HotkeyAction) -> some View {
        let size = CGSize(width: 34, height: 21)
        return ZStack {
            RoundedRectangle(cornerRadius: 3)
                .strokeBorder(Ink.line, lineWidth: 1)
            if let frac = action.preset?.frac {
                area(frac.x, frac.y, frac.w, frac.h, in: size, inset: 3, fill: 0.75)
            } else if let number = action.zoneNumber {
                // Tighter inset than a preset gets: a six-zone set drawn with
                // the three-point one loses its narrow zones altogether.
                ForEach(Array(model.zones(onScreen: 0).enumerated()), id: \.offset) { index, zone in
                    area(
                        zone.x, zone.y, zone.w, zone.h, in: size, inset: 1.5,
                        fill: index + 1 == number ? 0.75 : 0)
                }
            } else if let set = zoneSet(action) {
                // The whole arrangement rather than one zone of it, so it is
                // filled throughout and more faintly than a target is.
                ForEach(Array(set.zones.enumerated()), id: \.offset) { _, zone in
                    area(zone.x, zone.y, zone.w, zone.h, in: size, inset: 1.5, fill: 0.45)
                }
            } else {
                Image(systemName: action.symbol)
                    .font(.system(size: 11))
                    .foregroundStyle(Ink.tertiary)
            }
        }
        .frame(width: size.width, height: size.height)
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

    /// One rectangle of that picture. Filled where the window lands, outlined
    /// where it is only one of the zones around it.
    private func area(
        _ x: Double, _ y: Double, _ w: Double, _ h: Double,
        in size: CGSize, inset: CGFloat, fill: Double
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: 1.5)
        return Group {
            if fill > 0 {
                shape.fill(Ink.tertiary.opacity(fill))
            } else {
                shape.strokeBorder(Ink.line, lineWidth: 0.75)
            }
        }
        .frame(
            width: max(w * size.width - inset, 2),
            height: max(h * size.height - inset, 2)
        )
        .position(x: (x + w / 2) * size.width, y: (y + h / 2) * size.height)
    }
}
