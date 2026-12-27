import SwiftUI

/// Every button with words on it: a capsule of glass, or a solid one for the
/// single thing to press on a page. The label always keeps its full width; a
/// row that runs out of room wraps its buttons (`FlowLayout`) or folds them
/// into a `MoreMenu`.
struct ChipButtonStyle: ButtonStyle {
    var prominent = false
    /// Smaller, for a button inside a dense list or beside a line of text.
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        ChipLabel(
            configuration: configuration, prominent: prominent, compact: compact)
    }
}

extension ButtonStyle where Self == ChipButtonStyle {
    static var chip: ChipButtonStyle { ChipButtonStyle() }
    static var chipProminent: ChipButtonStyle { ChipButtonStyle(prominent: true) }
    static var chipCompact: ChipButtonStyle { ChipButtonStyle(compact: true) }
}

private struct ChipLabel: View {
    let configuration: ButtonStyleConfiguration
    let prominent: Bool
    let compact: Bool
    @Environment(\.isEnabled) private var enabled
    @Environment(\.glassOn) private var glassOn

    var body: some View {
        surface
            .opacity(enabled ? (configuration.isPressed && (prominent || !glassOn) ? 0.75 : 1) : 0.4)
            .contentShape([.interaction, .focusEffect], Capsule(style: .circular))
    }

    @ViewBuilder private var surface: some View {
        // Solid rather than tinted glass: the label has to keep its contrast
        // whatever colour is behind the window.
        if prominent {
            label.foregroundStyle(Ink.onProminent)
                .background(Capsule(style: .circular).fill(Ink.prominent))
        } else {
            label.foregroundStyle(Ink.text).glassCapsule(.control)
        }
    }

    private var label: some View {
        configuration.label
            .font(.system(size: compact ? 12 : 13, weight: .medium))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, compact ? 10 : 15)
            .frame(height: compact ? 24 : 32)
    }
}

/// The actions that did not fit, behind three dots.
///
///     MoreMenu { Button(String(localized: .zoneSetManage)) { … } }
struct MoreMenu<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        Menu {
            content
        } label: {
            Image(systemName: "ellipsis").frame(width: 2)
        }
        .menuStyle(.button)
        .buttonStyle(.chip)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel(Text(.commonMore))
        .help(String(localized: .commonMore))
    }
}
