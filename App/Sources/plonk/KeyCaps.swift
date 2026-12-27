import SwiftUI

/// A shortcut, drawn as the keys you press. Used everywhere a row has one, so
/// the keyboard is visible on the page that owns the action instead of only on
/// a list of shortcuts somewhere else.
struct KeyCaps: View {
    let parts: [String]
    /// Whether an unbound action says so. A list of shortcuts has to — a blank
    /// cell there reads as a rendering bug — but a button that simply has no
    /// shortcut should show nothing at all.
    var showsNone = false
    /// White on a zone's own colour, instead of the page's ink.
    var onZone = false

    var body: some View {
        HStack(spacing: 2) {
            if parts.isEmpty, showsNone {
                Text(.shortcutUnbound).font(.system(size: 12)).muted()
            }
            ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                Text(part)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(onZone ? Color.white : Ink.secondary)
                    .padding(.horizontal, 4)
                    .frame(minWidth: 18, minHeight: 20)
                    .overlay(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .strokeBorder(onZone ? Color.white.opacity(0.4) : Ink.line))
            }
        }
        .fixedSize()
    }
}
