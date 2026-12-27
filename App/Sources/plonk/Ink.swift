import AppKit
import SwiftUI

// The colours and sizes everything is drawn with, dark and light side by side.
// One accent, for controls; any other colour is a zone number (Ink+Zones).

enum Ink {
    /// Corners: a tile or a card, and the sidebar panel.
    static let radius: CGFloat = 12
    static let panelRadius: CGFloat = 14
    /// How far the sidebar panel sits from the window edge.
    static let inset: CGFloat = 10

    // MARK: Text

    /// What a row is about, and what the window draws text with unless told
    /// otherwise. For the quieter two use these rather than SwiftUI's
    /// `.secondary` and `.tertiary`, which are too faint over the desktop.
    static let text = adaptive(dark: rgb(0xEDEDEB), light: rgb(0x171717))
    /// A label that is not the selected one, a value beside a row.
    static let secondary = adaptive(dark: rgb(0xCACAC7), light: rgb(0x3C3E3C))
    /// Section headings, subtitles, badges, icons.
    static let tertiary = adaptive(dark: rgb(0xB2B2AF), light: rgb(0x4C4F4C))
    /// Text that must be read: something is off, or something failed.
    static let warning = adaptive(dark: rgb(0xF0B35A), light: rgb(0x8A5200))
    static let error = adaptive(dark: rgb(0xFF9A8F), light: rgb(0xB3261E))

    // MARK: Surfaces

    /// The window's own colour, solid. Laid thin over the desktop as `wash`.
    static let page = adaptive(dark: rgb(0x18181A), light: rgb(0xFAFAF9))
    static let wash = adaptive(dark: rgb(0x18181A, 0.76), light: rgb(0xFAFAF9, 0.78))
    /// The sidebar, where there is no glass to draw it with.
    static let panel = adaptive(dark: rgb(0xFFFFFF, 0.07), light: rgb(0xFFFFFF, 0.42))
    /// The command bar's tint, over the blur of what scrolls beneath it.
    static let bar = adaptive(dark: rgb(0x3A3A3C, 0.42), light: rgb(0xFFFFFF, 0.46))
    /// Buttons, selects, tiles: a lift off the page.
    static let control = adaptive(dark: rgb(0xFFFFFF, 0.10), light: rgb(0xFFFFFF, 0.55))
    /// The open row, the chosen segment. A lift, not the accent.
    static let selected = adaptive(dark: rgb(0xFFFFFF, 0.13), light: rgb(0x171717, 0.09))
    /// Sunk below the page: text fields, the frame around a canvas.
    static let well = adaptive(dark: rgb(0x000000, 0.30), light: rgb(0x171717, 0.07))
    /// Solid, for a label that floats over other content.
    static let float = adaptive(dark: rgb(0x1C1C1E), light: rgb(0xFFFFFF))

    // MARK: Lines

    /// Between rows, and under a tab bar.
    static let hairline = adaptive(dark: rgb(0xEDEDEB, 0.09), light: rgb(0x171717, 0.10))
    /// Around something small that needs an outline: a key cap, a well.
    static let line = adaptive(dark: rgb(0xEDEDEB, 0.18), light: rgb(0x171717, 0.20))
    /// Around glass and controls.
    static let edge = adaptive(dark: rgb(0xFFFFFF, 0.20), light: rgb(0xFFFFFF, 0.85))

    // MARK: Controls

    /// The one accent: switches that are on, sliders, the command prompt.
    static let accent = adaptive(dark: rgb(0x9CB5A6), light: rgb(0x3D6350))
    /// The one button to press on a page, and the text on it.
    static let prominent = adaptive(dark: rgb(0xEDEDEB), light: rgb(0x1F211F))
    static let onProminent = adaptive(dark: rgb(0x161617), light: rgb(0xFFFFFF))
    /// Something running until it is told to stop: the Awake icon. Colour only
    /// repeats what the words beside it say.
    static let lit = adaptive(dark: rgb(0xFCA829), light: rgb(0xB87400))
    static let switchOff = adaptive(dark: rgb(0x77777A), light: rgb(0xA9ADA9))
    static let knobOff = adaptive(dark: rgb(0xD6D6D3), light: rgb(0xFFFFFF))

    /// One colour per theme, resolved by whatever draws it, so a view needs no
    /// colour scheme of its own to pick the right one.
    private static func adaptive(dark: NSColor, light: NSColor) -> Color {
        Color(
            nsColor: NSColor(name: nil) {
                $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            })
    }

    private static func rgb(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
        NSColor(
            srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }

    /// `color` taken apart into HSB, changed by `adjust`, and put back
    /// together in device RGB. Unchanged when it has no RGB form.
    static func rebuilt(
        _ color: Color,
        _ adjust: (inout CGFloat, inout CGFloat, inout CGFloat) -> Void
    ) -> Color {
        guard let base = NSColor(color).usingColorSpace(.deviceRGB) else { return color }
        var hue = base.hueComponent
        var saturation = base.saturationComponent
        var brightness = base.brightnessComponent
        adjust(&hue, &saturation, &brightness)
        return Color(
            nsColor: NSColor(
                deviceHue: hue, saturation: saturation,
                brightness: brightness, alpha: base.alphaComponent))
    }
}

extension View {
    /// Text that is not the subject of its row: a footnote, a unit, a state.
    func muted() -> some View { foregroundStyle(Ink.tertiary) }

    /// A tile that groups several things into one object, such as one saved
    /// workspace. Sections and rows sit straight on the page and need none.
    func card() -> some View { modifier(TileSurface(fill: Ink.control, line: Ink.hairline)) }

    /// Something you type into or look into: sunk, not raised.
    func well(radius: CGFloat = 10) -> some View {
        modifier(TileSurface(radius: radius, fill: Ink.well, line: Ink.line))
    }
}

private struct TileSurface: ViewModifier {
    var radius = Ink.radius
    let fill: Color
    let line: Color

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background(shape.fill(fill))
            .overlay(shape.strokeBorder(line).allowsHitTesting(false))
    }
}
