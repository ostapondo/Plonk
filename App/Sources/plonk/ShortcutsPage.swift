import SwiftUI

// Every binding in one place, changed where it stands. The page that owns an
// action shows the same live binding, which is what keeps the two in step.

struct ShortcutsPage: View {
    @ObservedObject var model: AppModel

    @State private var restoring = false

    var body: some View {
        PageShell(title: .pageShortcuts) {
            // Every key of the user's own goes at once, and nothing brings them
            // back. In the alert Escape cancels, and Return restores nothing.
            Button(String(localized: .keysRestoreDefaults)) { restoring = true }
                .buttonStyle(.chip)
                .disabled(!model.config.hotkeysEnabled)
                .alert(String(localized: .keysRestoreTitle), isPresented: $restoring) {
                    Button(String(localized: .keysRestoreDefaults), role: .destructive) {
                        model.actions?.resetHotkeys()
                    }
                    Button(String(localized: .commonCancel), role: .cancel) {}
                } message: {
                    Text(.keysRestoreDetail)
                }
        } content: {
            SettingsSection(title: .tabGeneral, help: .keysHotkeysDetail) {
                ToggleRow(title: .homeHotkeys, isOn: model.binding(\.hotkeysEnabled))
                general(.shortcutGuide, help: .keysGuideHelp)
                general(.commandPalette, help: .keysPaletteHelp)
            }
            columns.modifier(dimmed)
            fromRectangle
        }
    }

    private var dimmed: Dimmed { Dimmed(off: !model.config.hotkeysEnabled) }

    private func general(_ action: HotkeyAction, help: LocalizedStringResource) -> some View {
        ShortcutRows(model: model, actions: [action])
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
                    case .action(let action): ShortcutRows(model: model, actions: [action])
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
                notice: .info(.keysRectangleURLsShort),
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
