import SwiftUI

/// Shortcuts that differ only in their last key, shown as one row until opened:
/// zone 1 to 9 on ⌃⌥ and the digit.
struct ShortcutRun: Identifiable {
    let id: String
    let title: LocalizedStringResource
    let actions: [HotkeyAction]
    /// The last key each action has while the run is regular, in order.
    let keys: [String]
    /// Those keys in one cap. Left and right are kept apart: the font joins
    /// the two into one arrow that points both ways.
    let span: String

    static let zones = numbered("zone", .keysZoneRun)
    static let zoneSets = numbered("layout", .keysZoneSetRun)
    static let focus = ShortcutRun(
        id: "focus", title: .keysFocusRun, actions: [.focusLeft, .focusRight, .focusUp, .focusDown],
        keys: ["←", "→", "↑", "↓"], span: "←↑↓→")

    private static func numbered(_ prefix: String, _ title: LocalizedStringResource) -> ShortcutRun {
        ShortcutRun(
            id: prefix, title: title,
            actions: (1...9).compactMap { HotkeyAction(rawValue: "\(prefix)\($0)") },
            keys: (1...9).map(String.init), span: "1–9")
    }

    enum Summary: Equatable {
        /// The keys every action shares, then the span.
        case keys([String])
        /// Rebound one by one: no single line of caps would be true.
        case custom
        /// None of them has a shortcut.
        case unbound
    }

    /// What the closed row may say, from the caps of every action.
    func summary(_ parts: [String: [String]]) -> Summary {
        let bound = actions.map { parts[$0.rawValue] ?? [] }
        if bound.allSatisfy(\.isEmpty) { return .unbound }
        guard let modifiers = bound.first?.dropLast(),
            zip(bound, keys).allSatisfy({ $0 == Array(modifiers) + [$1] })
        else { return .custom }
        return .keys(modifiers + [span])
    }
}

/// A run in a `SettingsSection`: one row that opens into the shortcuts in it,
/// each of which is changed on its own.
struct ShortcutRunRows: View {
    @ObservedObject var model: AppModel
    let run: ShortcutRun
    /// As in `ShortcutRows`, for the ones it opens into.
    var pictured = false
    @State private var open: Bool

    init(model: AppModel, run: ShortcutRun, pictured: Bool = false, open: Bool = false) {
        self.model = model
        self.run = run
        self.pictured = pictured
        _open = State(initialValue: open)
    }

    var body: some View {
        Button {
            open.toggle()
        } label: {
            header.contentShape([.interaction, .focusEffect], Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            DisclosureGroup(isExpanded: $open) {
                EmptyView()
            } label: {
                Text(run.title)
                if taken { Text(.shortcutAlreadyTaken) }
            }
        }
        if open {
            ShortcutRows(model: model, actions: run.actions, pictured: pictured).padding(.leading, 16)
        }
    }

    /// Whether macOS refused any of them. Said on the closed row too, or a
    /// conflict would be out of sight.
    private var taken: Bool { run.actions.contains { model.unavailableHotkeys.contains($0.rawValue) } }

    private var header: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Text(run.title).font(.system(size: 13)).lineLimit(2)
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .medium))
                    .rotationEffect(.degrees(open ? 90 : 0))
                    .muted()
            }
            Spacer(minLength: 12)
            if taken { TakenMark() }
            switch run.summary(model.hotkeyParts) {
            case .keys(let parts): KeyCaps(parts: parts)
            case .custom: Text(.keysCustom).font(.system(size: 12)).muted()
            case .unbound: KeyCaps(parts: [], showsNone: true)
            }
        }
        .frame(minHeight: 38)
    }
}

/// The mark on a shortcut another app already owns.
struct TakenMark: View {
    var body: some View {
        Image(systemName: "exclamationmark.triangle")
            .font(.system(size: 12))
            .foregroundStyle(Ink.warning)
            .help(String(localized: .shortcutAlreadyTaken))
            .accessibilityLabel(Text(.shortcutAlreadyTaken))
    }
}
