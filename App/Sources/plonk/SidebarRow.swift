import SwiftUI

/// One line of the sidebar: an icon, a name and a fact, or in the rail the icon
/// alone with the rest in a label beside it.
struct SidebarRow: View {
    let title: String
    let icon: String
    /// The short fact on the right.
    var badge: String?
    /// The same fact spelled out, for the rail's label and VoiceOver.
    var badgeDetail: String?
    /// A small mark on the icon in the rail, for a fact worth seeing there.
    var dot = false
    /// What VoiceOver says instead of the title, where the title is not enough.
    var spoken: String?
    var tint: Color?
    var selected = false
    let rail: Bool
    let action: () -> Void
    @State private var hovered = false
    @FocusState private var focused: Bool

    var body: some View {
        Button(action: action) {
            Group {
                if rail {
                    symbol
                        .overlay(alignment: .topTrailing) {
                            if dot { Circle().fill(Ink.accent).frame(width: 6, height: 6).offset(x: 6, y: -3) }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 32)
                } else {
                    HStack(spacing: 10) {
                        symbol
                        Text(title)
                            .font(.system(size: 13, weight: selected ? .medium : .regular))
                            .foregroundStyle(selected ? Ink.text : Ink.secondary)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        if let badge {
                            Text(badge).font(.system(size: 12)).muted().lineLimit(1)
                        }
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 30)
                }
            }
            .background(SidebarSelectionPill.shape.fill(hovered && !selected ? Ink.hairline : .clear))
            .contentShape([.interaction, .focusEffect], SidebarSelectionPill.shape)
        }
        .buttonStyle(.plain)
        .focused($focused)
        .onHover { hovered = $0 }
        .sidebarSelection(selected)
        .railLabel(title, detail: badgeDetail, shown: rail && (hovered || focused))
        .accessibilityLabel(spoken ?? title)
        .accessibilityValue(badgeDetail ?? badge ?? "")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var symbol: some View {
        Image(systemName: icon)
            .font(.system(size: 13, weight: .regular))
            .foregroundStyle(tint ?? (selected ? Ink.text : rail ? Ink.secondary : Ink.tertiary))
            .frame(width: 16, height: 16)
    }
}
