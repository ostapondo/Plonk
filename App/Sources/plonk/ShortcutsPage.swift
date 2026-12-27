import SwiftUI

// Every binding in one place, changed where it stands. The page that owns an
// action shows the same live binding, which is what keeps the two in step.

struct ShortcutsPage: View {
    @ObservedObject var model: AppModel

    var body: some View {
        PageShell(title: .pageShortcuts) {
            Button(String(localized: .keysRestoreDefaults)) { model.actions?.resetHotkeys() }
                .buttonStyle(.chip)
                .disabled(!model.config.hotkeysEnabled)
        } content: {
            SettingsSection(title: .tabGeneral, help: .keysHotkeysDetail) {
                ToggleRow(title: .keysHotkeys, isOn: model.binding(\.hotkeysEnabled))
                general(.shortcutGuide, help: .keysGuideHelp)
                general(.commandPalette, help: .keysPaletteHelp)
            }
            columns.modifier(dimmed)
            fromRectangle
        }
    }

    private var dimmed: Dimmed { Dimmed(off: !model.config.hotkeysEnabled) }

    private func general(_ action: HotkeyAction, help: LocalizedStringResource) -> some View {
        ShortcutRows(model: model, actions: [action], pictured: false)
            .preference(key: HelpTopicsKey.self, value: [HelpTopic(title: action.title, text: help)])
            .modifier(dimmed)
    }

    @ViewBuilder private var columns: some View {
        let columns = KeyboardGroup.columns(showing: model.isEnabled)
        if columns.count == 2 {
            Columns {
                groups(columns[0])
            } trailing: {
                groups(columns[1])
            }
        } else if let only = columns.first {
            VStack(alignment: .leading, spacing: ColumnsLayout.stackSpacing) { groups(only) }
        }
    }

    private func groups(_ groups: [KeyboardGroup]) -> some View {
        ForEach(groups) { group in
            SettingsSection(title: group.title) {
                ForEach(Array(group.rows.enumerated()), id: \.offset) { _, row in
                    switch row {
                    case .action(let action): ShortcutRows(model: model, actions: [action], pictured: false)
                    case .run(let run): ShortcutRunRows(model: model, run: run)
                    }
                }
            }
        }
    }

    /// The two halves of moving over.
    ///
    /// Only the import is dimmed with the keys. A URL runs its action whatever
    /// the keys are doing, so greying the switch would misdescribe the surface
    /// SECURITY.md documents.
    private var fromRectangle: some View {
        SettingsSection(title: .keysFromRectangle) {
            SettingRow(title: .keysImportRectangle, detail: .keysImportRectangleHelp) {
                Button(String(localized: .keysImportRectangleButton)) {
                    model.actions?.importFromRectangle()
                }
                .buttonStyle(.chip)
            }
            .modifier(dimmed)
            ToggleRow(
                title: .keysRectangleURLs,
                detail: .keysRectangleURLsHelp,
                isOn: model.binding(
                    \.holdsRectangleURLs,
                    set: { $0.update(\.handleRectangleURLs, to: $1) }))
        }
    }
}

private struct Dimmed: ViewModifier {
    let off: Bool

    func body(content: Content) -> some View {
        content.opacity(off ? 0.5 : 1).disabled(off)
    }
}
