import SwiftUI

/// One theme to choose: what it looks like, its name and what it means.
struct ThemeCard: View {
    let theme: AppearanceSettings.Theme
    let selected: Bool
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            VStack(alignment: .leading, spacing: 8) {
                ThemePreview(theme: theme)
                    .frame(height: 96)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                // The note goes under the name where it does not fit beside it,
                // and in every card where it does not fit in one.
                ViewThatFits(in: .horizontal) {
                    ZStack {
                        ForEach(AppearanceSettings.Theme.allCases) { line($0).hidden() }
                        line(theme)
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        name(theme)
                        note(theme).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, 4)
            }
            .padding(9)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(shape.fill(Ink.control))
            .overlay(shape.strokeBorder(selected ? Ink.text : Ink.line, lineWidth: selected ? 2 : 1))
            .contentShape([.interaction, .focusEffect], shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            Text(.appearanceThemeHelp(String(localized: theme.title), String(localized: theme.note)))
        )
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 14, style: .continuous) }

    private func line(_ theme: AppearanceSettings.Theme) -> some View {
        HStack(spacing: 8) {
            name(theme).fixedSize()
            Spacer(minLength: 0)
            note(theme).fixedSize()
        }
    }

    private func name(_ theme: AppearanceSettings.Theme) -> some View {
        Text(theme.title).font(.system(size: 13)).foregroundStyle(Ink.text)
    }

    private func note(_ theme: AppearanceSettings.Theme) -> some View {
        Text(theme.note).font(.system(size: 12)).muted()
    }
}

/// A drawing of what a theme looks like, not a live view of one: the colours
/// are literal so the light card stays light while the app is in the dark
/// theme, which is the whole point of showing three of them at once.
private struct ThemePreview: View {
    let theme: AppearanceSettings.Theme

    var body: some View {
        switch theme {
        case .dark: pane(dark: true)
        case .light: pane(dark: false)
        case .system:
            // Both drawn full width, the dark one cut to the left half, so the
            // seam is in the middle of the picture.
            pane(dark: false).overlay { pane(dark: true).clipShape(LeftHalf()) }
        }
    }

    private struct LeftHalf: Shape {
        func path(in rect: CGRect) -> Path {
            Path(CGRect(x: rect.minX, y: rect.minY, width: rect.width / 2, height: rect.height))
        }
    }

    private func pane(dark: Bool) -> some View {
        let panel = dark ? Color(red: 0.094, green: 0.094, blue: 0.102) : Color(red: 0.980, green: 0.980, blue: 0.976)
        let raised = dark ? Color(red: 0.185, green: 0.185, blue: 0.193) : Color(red: 0.925, green: 0.925, blue: 0.920)
        let bar = dark ? Color(red: 0.36, green: 0.36, blue: 0.37) : Color(red: 0.76, green: 0.76, blue: 0.755)
        return GeometryReader { geo in
            HStack(spacing: 0) {
                VStack(spacing: 6) {
                    ForEach(0..<3, id: \.self) { _ in Capsule().fill(bar).frame(height: 5) }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 10)
                .frame(width: geo.size.width * 0.34)
                .frame(maxHeight: .infinity, alignment: .top)
                .background(raised)
                VStack(spacing: 6) {
                    ForEach(0..<2, id: \.self) { _ in RoundedRectangle(cornerRadius: 4).fill(raised).frame(height: 24) }
                }
                .padding(10)
                .frame(maxHeight: .infinity, alignment: .top)
            }
            .background(panel)
        }
    }
}
