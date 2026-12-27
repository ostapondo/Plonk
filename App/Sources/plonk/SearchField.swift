import SwiftUI

/// The search button's ground: a capsule of glass, or the old quiet fill.
struct SearchField: ViewModifier {
    @Environment(\.glassOn) private var glassOn

    @ViewBuilder func body(content: Content) -> some View {
        if glassOn {
            content.glassCapsule(.control)
        } else {
            content.background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.primary.opacity(0.08)))
        }
    }
}
