import SwiftUI

// Surfaces that are not a plain pane of glass: a group inside a panel, a
// floating palette, a tile that is itself a button.

extension Ink {
    /// A floating panel over other windows: the palettes.
    static let floatRadius: CGFloat = 22
    /// A smaller one in the corner of the screen: the menu bar panel, a notice.
    static let cornerRadius: CGFloat = 20
}

private struct FloatingPanelSurface: ViewModifier {
    let radius: CGFloat
    @Environment(\.glassOn) private var glassOn

    @ViewBuilder func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        // The window's own wash either way: these float over whatever is on
        // the desktop, and their text has to keep its contrast there.
        if glassOn {
            // Clipped as well: glass draws behind the content but does not
            // stop a scrolled row from running out past the corners.
            content.clipShape(shape)
                .glassSurface(radius: radius, style: GlassStyle(tint: Ink.wash))
                // The glass casts a soft shadow of its own. The window's shadow
                // is drawn round everything that is not clear, so it traced that
                // one, out to the square corners of the window.
                .clipShape(shape)
        } else {
            content
                .background(Ink.wash)
                .background(VisualEffect(material: .popover))
                .clipShape(shape)
                .overlay(shape.strokeBorder(Ink.edge).allowsHitTesting(false))
        }
    }
}

extension View {
    /// The row a list's arrow keys are on: a lift, inset from the panel edge.
    func rowHighlight(_ on: Bool, radius: CGFloat = 6) -> some View {
        background(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(on ? Ink.selected : Color.clear))
    }

    /// A tile that is itself a button, such as a quick action.
    func cardControl() -> some View { glassSurface(radius: Ink.radius, style: .control) }

    /// The whole surface of a panel floating over other windows, such as the
    /// command palette.
    func floatingPanel(radius: CGFloat = Ink.floatRadius) -> some View {
        modifier(FloatingPanelSurface(radius: radius))
    }
}
