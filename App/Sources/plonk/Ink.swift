import AppKit
import SwiftUI

// Neutral content surfaces sit behind glass navigation and controls. Both
// themes are explicit because the app can override the system appearance.

enum Ink {
    static let radius: CGFloat = 18
    /// The sidebar panel's corner, and how far it sits from the window edge.
    static let panelRadius: CGFloat = 20
    static let inset: CGFloat = 14

    /// The ground: what the window is, behind the sidebar and the page.
    static func page(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.105, green: 0.111, blue: 0.108)
            : Color(red: 0.925, green: 0.931, blue: 0.922)
    }

    /// Everything that is not the ground sits on one of these, a step in front.
    static func card(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.19, green: 0.201, blue: 0.193)
            : Color(red: 0.989, green: 0.991, blue: 0.984)
    }

    /// A step above a card: selected rows, insets, the strip behind a preview.
    static func raised(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.235, green: 0.247, blue: 0.237)
            : Color(red: 0.945, green: 0.952, blue: 0.939)
    }

    /// The pill under the sidebar row that is open: a lift, not the accent.
    /// The accent belongs to controls; a row that is merely where you are
    /// does not need to shout it.
    static func selection(_ scheme: ColorScheme) -> Color {
        Color.primary.opacity(scheme == .dark ? 0.13 : 0.09)
    }

    /// The same pill as glass: the control tint barely there, so the row reads
    /// as picked out without the accent shouting across the sidebar.
    static func selectionTint(_ scheme: ColorScheme) -> Color {
        controlTint(scheme).opacity(scheme == .dark ? 0.30 : 0.22)
    }

    /// How much of the ground is laid over the desktop blur. Liquid Glass needs
    /// something behind it to bend, so on 26 the wash only steadies the text.
    static func groundWash(_ scheme: ColorScheme, glass: Bool) -> Double {
        if glass { return scheme == .dark ? 0.35 : 0.25 }
        return scheme == .dark ? 0.87 : 0.82
    }

    static func stroke(_ scheme: ColorScheme) -> Color {
        Color.primary.opacity(scheme == .dark ? 0.11 : 0.09)
    }

    static func glassEdge(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.17) : Color.white.opacity(0.75)
    }

    static func controlTint(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.61, green: 0.71, blue: 0.65)
            : Color(red: 0.30, green: 0.43, blue: 0.36)
    }

    static func shadow(_ scheme: ColorScheme) -> Color {
        Color.black.opacity(scheme == .dark ? 0.28 : 0.09)
    }

    static var hairline: Color { Color.primary.opacity(0.08) }
    static var capFill: Color { Color.primary.opacity(0.06) }
    static var capStroke: Color { Color.primary.opacity(0.13) }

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

/// A small-capitals heading: the eyebrow over a card, a section, a sidebar
/// group. Sizes vary a little by place, so both are stated at the call.
struct Eyebrow: View {
    let text: String
    var size: CGFloat = 10
    var kerning: CGFloat = 0.8

    init(_ title: LocalizedStringResource, size: CGFloat = 10, kerning: CGFloat = 0.8) {
        self.init(verbatim: String(localized: title), size: size, kerning: kerning)
    }

    /// For text already localized, like a heading a manager handed over.
    init(verbatim text: String, size: CGFloat = 10, kerning: CGFloat = 0.8) {
        self.text = text
        self.size = size
        self.kerning = kerning
    }

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: size, weight: .bold))
            .kerning(kerning)
            .muted()
    }
}

extension View {
    /// A raised surface: everything that is not the page background sits on one.
    func card() -> some View { modifier(CardSurface()) }

    /// Text that is not the subject of its row: card headings, the note under a
    /// card, a footnote.
    ///
    /// Deliberately not `.tertiary`. macOS draws that at roughly a quarter
    /// opacity, which is quiet on white and very nearly gone on the dark page —
    /// the headings and the notes were being lost against it. This is the same
    /// intent, stated as a colour that holds in both themes.
    func muted() -> some View { modifier(MutedText()) }
}

private struct MutedText: ViewModifier {
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content.foregroundStyle(scheme == .dark ? Color(white: 0.68) : Color(white: 0.42))
    }
}

private struct CardSurface: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.glassOn) private var glassOn

    @ViewBuilder func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Ink.radius, style: .continuous)
        if glassOn {
            // A card is a pane of glass over the desktop blur: no fill of its
            // own, so the page reads through it the way the sidebar does.
            content.glassSurface(radius: Ink.radius)
        } else {
            // The shadow sits on the fill, not on the card: a shadow on the
            // content makes SwiftUI rasterize the whole subtree offscreen on
            // every layout pass.
            content
                .background(
                    shape.fill(.regularMaterial)
                        .overlay(shape.fill(Ink.card(scheme).opacity(scheme == .dark ? 0.40 : 0.55)))
                        .shadow(color: Ink.shadow(scheme), radius: 14, y: 5)
                )
                .overlay(shape.strokeBorder(Ink.glassEdge(scheme)))
        }
    }
}

/// A group heading with a rule that runs to the edge, and room for a note that
/// says something the rows themselves cannot.
struct SectionHead: View {
    let title: LocalizedStringResource
    var note: LocalizedStringResource?

    var body: some View {
        HStack(spacing: 9) {
            Eyebrow(title, kerning: 0.9)
            Rectangle().fill(Ink.hairline).frame(height: 1)
            if let note {
                Text(note).font(.caption2).muted().lineLimit(1)
            }
        }
    }
}

/// A shortcut, drawn as the keys you press. Used everywhere a row has one, so
/// the keyboard is visible on the page that owns the action instead of only on
/// a list of shortcuts somewhere else.
struct KeyCaps: View {
    let parts: [String]
    /// Whether an unbound action says so. A list of shortcuts has to — a blank
    /// cell there reads as a rendering bug — but a button that simply has no
    /// shortcut should show nothing at all.
    var showsNone = false

    var body: some View {
        HStack(spacing: 3) {
            if parts.isEmpty, showsNone {
                Text(.shortcutUnbound).font(.caption).muted()
            }
            ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                Text(part)
                    .font(.system(size: 11, weight: .medium))
                    .frame(minWidth: 13)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Ink.capFill))
                    .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(Ink.capStroke))
            }
        }
    }
}

/// One fact about whether the app can do its job. Green states it in a word;
/// anything else says what is wrong and offers the fix.
struct StatusPill: View {
    let title: LocalizedStringResource
    let ok: Bool
    var fix: (() -> Void)?

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(ok ? Color.green : Color.orange)
                .frame(width: 6, height: 6)
                .shadow(color: (ok ? Color.green : Color.orange).opacity(0.7), radius: 3)
            Text(title).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
            if !ok, let fix {
                Button(String(localized: .appGrant), action: fix).buttonStyle(.link).font(.system(size: 11))
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(Capsule().fill(ok ? Ink.card(scheme) : Color.orange.opacity(0.12)))
        .overlay(Capsule().strokeBorder(ok ? Ink.stroke(scheme) : Color.orange.opacity(0.35)))
    }
}

/// A button drawn as a chip: a capsule of glass, or the accent-tinted glass
/// when it is the one thing to press. On systems without Liquid Glass it falls
/// back to a lift off the card, or white on the accent.
struct ChipButtonStyle: ButtonStyle {
    var prominent = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var enabled
    @Environment(\.glassOn) private var glassOn

    func makeBody(configuration: Configuration) -> some View {
        let label = configuration.label
            .font(.system(size: 12.5, weight: .semibold))
            .lineLimit(1)
            .foregroundStyle(prominent ? Color.white : Color.primary)
            .padding(.horizontal, 14)
            .frame(height: 28)
        return Group {
            if glassOn {
                label.glassCapsule(prominent ? .prominent(Color.accentColor) : .control)
            } else {
                label.background(
                    Capsule(style: .continuous)
                        .fill(
                            prominent
                                ? AnyShapeStyle(Color.accentColor)
                                : AnyShapeStyle(Color.primary.opacity(scheme == .dark ? 0.10 : 0.07))))
            }
        }
        // Interactive glass answers a press itself; only the fallback dims.
        .opacity(configuration.isPressed && !glassOn ? 0.75 : enabled ? 1 : 0.4)
        .scaleEffect(configuration.isPressed && !glassOn ? 0.97 : 1)
        .animation(.spring(duration: 0.25), value: configuration.isPressed)
        .contentShape(Capsule(style: .continuous))
    }
}

extension ButtonStyle where Self == ChipButtonStyle {
    static var chip: ChipButtonStyle { ChipButtonStyle() }
    static var chipProminent: ChipButtonStyle { ChipButtonStyle(prominent: true) }
}
