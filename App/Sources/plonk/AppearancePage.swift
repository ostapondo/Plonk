import SwiftUI

// Theme and accent. Both reach further than this window: the theme decides the
// appearance every panel is drawn with, and the accent is what the zone overlay
// and the HUD tint themselves with unless the Zones page overrides the colour.

struct AppearancePage: View {
    @ObservedObject var model: AppModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        PageShell(title: .pageAppearance, subtitle: .appearancePageHelp) {
            SectionHead(title: .appearanceTheme, note: .appearanceThemeNote)
            themes
            SectionHead(title: .appearanceAccent)
            accents
            Text(.appearanceAccentNote)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            SettingsCard(title: .appearanceMaterial) {
                // Shown off where it cannot be on, so the switch and the line
                // under it say the same thing.
                ToggleRow(
                    title: .appearanceLiquidGlass,
                    detail: GlassSupport.systemSupports
                        ? .appearanceLiquidGlassDetail
                        : .appearanceLiquidGlassUnavailable,
                    isOn: GlassSupport.systemSupports
                        ? model.binding(\.appearance.liquidGlass)
                        : .constant(false)
                )
                .disabled(!GlassSupport.systemSupports)
            }
        }
    }

    // MARK: - Theme

    private var themes: some View {
        HStack(spacing: 12) {
            ForEach(AppearanceSettings.Theme.allCases) { theme in
                card(theme)
            }
        }
    }

    private func card(_ theme: AppearanceSettings.Theme) -> some View {
        let selected = model.config.appearance.resolvedTheme == theme
        return Button {
            model.actions?.update(\.appearance.theme, to: theme.rawValue)
        } label: {
            VStack(alignment: .leading, spacing: 9) {
                ThemePreview(theme: theme)
                    .frame(height: 96)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(Ink.stroke(scheme)))
                HStack(spacing: 7) {
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 13))
                        .foregroundStyle(selected ? Ink.controlTint(scheme) : Color.secondary)
                    Text(theme.title).font(.system(size: 12.5, weight: .medium))
                    Spacer(minLength: 4)
                    Text(theme.note).font(.system(size: 10.5)).muted()
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity)
            .insetSurface(radius: Ink.insetRadius + 2)
            .overlay(
                RoundedRectangle(cornerRadius: Ink.insetRadius + 2, style: .continuous)
                    .strokeBorder(
                        selected ? Ink.controlTint(scheme) : Ink.stroke(scheme),
                        lineWidth: selected ? 1.5 : 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(
            String(
                localized: .appearanceThemeHelp(
                    String(localized: theme.title),
                    String(localized: theme.note))))
    }

    // MARK: - Accent

    /// Set the accent and show it. The zone overlay tints itself with the
    /// accent unless it was given a colour of its own, so a flash is how the
    /// choice is seen on something other than this page.
    private func chooseAccent(_ hex: String?) {
        model.actions?.update(\.appearance.accentHex, to: hex)
        model.actions?.flashZones()
    }

    private var accents: some View {
        // The swatches and the switch share a line where there is room and
        // stack where there is not; either way the label stays on one line
        // instead of folding into a column beside the switch.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 9) {
                swatches
                Spacer(minLength: 12)
                systemAccent
            }
            VStack(alignment: .leading, spacing: 12) {
                swatches
                systemAccent
            }
        }
        .padding(13)
        .card()
    }

    private var swatches: some View {
        HStack(spacing: 9) {
            ForEach(AppearanceSettings.accentChoices, id: \.self) { hex in
                swatch(hex)
            }
        }
        .fixedSize()
    }

    private var systemAccent: some View {
        HStack(spacing: 9) {
            Text(.appearanceMatchSystemAccent).font(.system(size: 12)).foregroundStyle(.secondary)
                .lineLimit(1)
            Toggle(
                "",
                isOn: Binding(
                    get: { model.config.appearance.accentHex == nil },
                    set: { chooseAccent($0 ? nil : AppearanceSettings.accentChoices.first) }
                )
            )
            .labelsHidden().toggleStyle(.switch).controlSize(.small)
            .help(String(localized: .appearanceFollowSystemAccent))
        }
        .fixedSize()
    }

    private func swatch(_ hex: String) -> some View {
        let selected = model.config.appearance.accentHex?.caseInsensitiveCompare(hex) == .orderedSame
        let colour = Color(nsColor: ZoneAppearance.color(fromHex: hex) ?? .controlAccentColor)
        return Button {
            chooseAccent(hex)
        } label: {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(colour)
                .frame(width: 26, height: 26)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Color.black.opacity(0.12))
                )
                .padding(3)
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(selected ? colour : .clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .help(hex)
    }
}

/// A drawing of what a theme looks like, not a live view of one: the colours
/// are literal so the light card stays light while the app is in the dark
/// theme, which is the whole point of showing three of them at once.
struct ThemePreview: View {
    let theme: AppearanceSettings.Theme

    private static let darkSide = Color(red: 0.17, green: 0.18, blue: 0.174)
    private static let darkPanel = Color(red: 0.105, green: 0.111, blue: 0.108)
    private static let darkBar = Color(red: 0.35, green: 0.37, blue: 0.35)
    private static let lightSide = Color(red: 0.967, green: 0.971, blue: 0.962)
    private static let lightPanel = Color(red: 0.925, green: 0.931, blue: 0.922)
    private static let lightBar = Color(red: 0.76, green: 0.78, blue: 0.75)

    var body: some View {
        switch theme {
        case .dark: pane(dark: true)
        case .light: pane(dark: false)
        case .system: split
        }
    }

    /// Both halves drawn full width, the dark one clipped to the left half, so
    /// the seam falls in the middle of the picture rather than on a boundary
    /// that happens to be there.
    private var split: some View {
        pane(dark: false)
            .overlay(alignment: .leading) {
                GeometryReader { geo in
                    pane(dark: true)
                        .frame(width: geo.size.width)
                        .clipShape(Rectangle().offset(x: -geo.size.width / 2))
                }
            }
            .overlay(alignment: .center) {
                Rectangle().fill(Color.primary.opacity(0.45)).frame(width: 1)
            }
    }

    private func pane(dark: Bool) -> some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 5) {
                bar(width: 0.55, gradient: true, dark: dark)
                bar(width: 0.8, gradient: false, dark: dark)
                bar(width: 0.65, gradient: false, dark: dark)
                bar(width: 0.75, gradient: false, dark: dark)
                Spacer(minLength: 0)
            }
            .padding(7)
            .frame(width: 60)
            .frame(maxHeight: .infinity)
            .background(dark ? Self.darkSide : Self.lightSide)

            VStack(alignment: .leading, spacing: 6) {
                bar(width: 0.5, gradient: false, dark: dark)
                RoundedRectangle(cornerRadius: 4)
                    .fill(dark ? Self.darkSide : .white)
                    .frame(height: 22)
                RoundedRectangle(cornerRadius: 4)
                    .fill(dark ? Self.darkSide : .white)
                    .frame(height: 22)
                Spacer(minLength: 0)
            }
            .padding(8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(dark ? Self.darkPanel : Self.lightPanel)
        }
    }

    private func bar(width: CGFloat, gradient: Bool, dark: Bool) -> some View {
        GeometryReader { geo in
            RoundedRectangle(cornerRadius: 3)
                .fill(
                    gradient
                        ? AnyShapeStyle(dark ? Color(white: 0.67) : Color(white: 0.38))
                        : AnyShapeStyle(dark ? Self.darkBar : Self.lightBar)
                )
                .frame(width: geo.size.width * width, height: 5)
        }
        .frame(height: 5)
    }
}
