import SwiftUI

// What the command palette and the zone set palette are both built from.

enum PaletteMetrics {
    static let fieldHeight: CGFloat = 64
    static let rowHeight: CGFloat = 40
    static let footerHeight: CGFloat = 40
}

/// The keys that drive a palette, along its foot.
struct PaletteFooter: View {
    let hints: [(keys: [String], label: LocalizedStringResource)]

    var body: some View {
        HStack(spacing: 20) {
            ForEach(Array(hints.enumerated()), id: \.offset) { _, hint in
                HStack(spacing: 8) {
                    KeyCaps(parts: hint.keys)
                    Text(hint.label).font(.system(size: 12)).muted().lineLimit(1)
                }
                .accessibilityElement(children: .combine)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .frame(height: PaletteMetrics.footerHeight)
        .background(Ink.panel)
        .overlay(alignment: .top) { Hairline() }
    }
}
