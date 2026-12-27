import SwiftUI

// Theme and accent. Both reach further than this window: the theme decides the
// appearance every panel is drawn with, and the accent is what the zone overlay
// tints itself with unless the Zones page overrides the colour.

struct AppearancePage: View {
    @ObservedObject var model: AppModel

    var body: some View {
        PageShell(title: .pageAppearance) {
            VStack(alignment: .leading, spacing: 8) {
                SectionHead(title: .appearanceTheme, help: .appearanceThemeNote)
                HStack(spacing: 12) {
                    ForEach(AppearanceSettings.Theme.allCases) { theme in
                        ThemeCard(theme: theme, selected: model.config.appearance.resolvedTheme == theme) {
                            model.actions?.update(\.appearance.theme, to: theme.rawValue)
                        }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            SettingsSection(title: .appearanceAccent, help: .appearanceAccentNote) {
                FlowLayout {
                    ForEach(AppearanceSettings.accentChoices, id: \.self) { swatch($0) }
                }
                .padding(.top, 4)
                .padding(.bottom, 12)
                ToggleRow(
                    title: .appearanceMatchSystemAccent,
                    detail: .appearanceFollowSystemAccent,
                    isOn: Binding(
                        get: { model.config.appearance.accentHex == nil },
                        set: { chooseAccent($0 ? nil : AppearanceSettings.accentChoices.first) }))
            }
            SettingsSection(title: .appearanceMaterial) {
                // Shown off where it cannot be on, with the reason in sight.
                ToggleRow(
                    title: .appearanceLiquidGlass,
                    detail: .appearanceLiquidGlassDetail,
                    notice: GlassSupport.systemSupports ? nil : .info(.appearanceLiquidGlassUnavailable),
                    isOn: GlassSupport.systemSupports
                        ? model.binding(\.appearance.liquidGlass)
                        : .constant(false)
                )
                .disabled(!GlassSupport.systemSupports)
            }
        }
    }

    // MARK: - Accent

    /// Set the accent and show it. The zone overlay tints itself with the
    /// accent unless it was given a colour of its own, so a flash is how the
    /// choice is seen on something other than this page.
    private func chooseAccent(_ hex: String?) {
        model.actions?.update(\.appearance.accentHex, to: hex)
        model.actions?.flashZones()
    }

    private func swatch(_ hex: String) -> some View {
        let selected = model.config.appearance.accentHex?.caseInsensitiveCompare(hex) == .orderedSame
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        return Button {
            chooseAccent(hex)
        } label: {
            shape
                .fill(Color(nsColor: ZoneAppearance.color(fromHex: hex) ?? .controlAccentColor))
                .strokeBorder(Ink.line)
                .frame(width: 28, height: 28)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(selected ? Ink.text : .clear, lineWidth: 2)
                        .padding(-4)
                )
                .contentShape([.interaction, .focusEffect], shape)
        }
        .buttonStyle(.plain)
        .help(hex)
        .accessibilityLabel(Text(.appearanceAccentNamed(hex)))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
