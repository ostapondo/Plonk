import SwiftUI

/// The bar floating over the foot of every page: one way to run anything. It
/// opens the command palette, and so does the shortcut drawn on it.
struct CommandBar: View {
    static let height: CGFloat = 48
    /// From the bar to the window's bottom edge.
    static let margin: CGFloat = 14

    let open: () -> Void
    @Environment(\.glassOn) private var glassOn

    var body: some View {
        // The key belongs to this window rather than being a global hotkey:
        // every app has a use of its own for it.
        Button(action: open) {
            HStack(spacing: 12) {
                Text(verbatim: ">")
                    .font(.system(size: 15, weight: .medium, design: .monospaced))
                    .foregroundStyle(Ink.accent)
                Text(.appRunACommand).font(.system(size: 13, design: .monospaced)).muted()
                Spacer(minLength: 0)
                KeyCaps(parts: ["⌘", "K"])
            }
            .padding(.horizontal, 21)
            .frame(height: Self.height)
            .glassCapsule(.bar)
            .contentShape([.interaction, .focusEffect], Capsule(style: .circular))
        }
        .buttonStyle(.plain)
        .keyboardShortcut("k", modifiers: .command)
        // Glass casts its own.
        .shadow(color: .black.opacity(glassOn ? 0 : 0.22), radius: 12, y: 8)
        .accessibilityLabel(Text(.appRunACommand))
        .padding(.horizontal, 22)
        .padding(.bottom, Self.margin)
    }
}
