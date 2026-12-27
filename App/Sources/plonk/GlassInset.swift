import SwiftUI

// Surfaces that are not a plain pane of glass: a group inside a panel, a
// floating palette, a tile that is itself a button.

extension Ink {
    /// A floating panel over other windows: the palettes.
    static let floatRadius: CGFloat = 26
}

private struct FloatingPanelSurface: ViewModifier {
    @Environment(\.glassOn) private var glassOn

    @ViewBuilder func body(content: Content) -> some View {
        if glassOn {
            let shape = RoundedRectangle(cornerRadius: Ink.floatRadius, style: .continuous)
            // Clipped as well: glass draws behind the content but does not
            // stop a scrolled row from running out past the corners.
            content.clipShape(shape).glassSurface(radius: Ink.floatRadius)
        } else {
            let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
            content
                .background(VisualEffect(material: .popover))
                .clipShape(shape)
                .overlay(shape.strokeBorder(Ink.line))
        }
    }
}

extension View {
    /// A static inset inside a panel: a row tile, a list, a preview strip.
    func insetSurface(radius: CGFloat = Ink.radius) -> some View {
        background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Ink.control))
    }

    /// The row a list's arrow keys are on: a rounded wash of the accent,
    /// inset from the panel edge, instead of a full-width bar.
    func rowHighlight(_ on: Bool, radius: CGFloat = 10) -> some View {
        background(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(on ? Color.accentColor.opacity(0.16) : Color.clear))
    }

    /// A tile that is itself a button, such as a quick action.
    func cardControl() -> some View { glassSurface(radius: Ink.radius, style: .control) }

    /// The whole surface of a floating panel such as the command palette.
    func floatingPanel() -> some View { modifier(FloatingPanelSurface()) }
}
