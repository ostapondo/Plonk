import AppKit

/// How zones are drawn and how much room they leave. Kept together so the
/// overlay and the placement that follows a drop cannot drift apart.
struct ZoneAppearance: Equatable {
    /// Points of empty space left around each zone, in the drawing and in the
    /// window that lands there.
    var gap: CGFloat = 0
    var opacity: CGFloat = 1
    /// One colour for the whole overlay. Nil gives each zone its own.
    var color: NSColor?
    var showNumbers = true

    /// How the overlay is drawn, worked out from the settings. One place, so
    /// the zone drawing and the pointer tools cannot end up a different
    /// colour from each other.
    init(_ config: Config) {
        gap = CGFloat(config.zoneGap)
        opacity = CGFloat(config.zoneOpacity)
        // Falls back to the accent, so the overlay is part of the theme, but
        // only to one that was chosen: matching the system accent leaves each
        // zone the colour of its number.
        color =
            Self.color(fromHex: config.zoneColorHex)
            ?? Self.color(fromHex: config.appearance.accentHex)
        showNumbers = config.zoneNumbersVisible
    }

    init() {}

    /// One colour, for the things that are not a zone: the ruler and the
    /// pointer tools share it so the desk stays one colour.
    var tint: NSColor { color ?? .controlAccentColor }

    /// The colour of a particular zone. Colour is the zone number, so each gets
    /// its own hue — unless an explicit colour is set for the set, in which
    /// case that wins and the whole overlay is one colour, as it used to be.
    func tint(for index: Int) -> NSColor { color ?? Ink.zoneTint(index) }

    /// "#RRGGBB" as stored in config. Anything else is nil, which means the
    /// accent colour — a bad string in a hand-edited file should not be fatal.
    static func color(fromHex hex: String?) -> NSColor? {
        guard var text = hex?.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return nil }
        if text.hasPrefix("#") { text.removeFirst() }
        guard text.count == 6, let value = UInt32(text, radix: 16) else { return nil }
        return NSColor(
            srgbRed: CGFloat((value >> 16) & 0xFF) / 255,
            green: CGFloat((value >> 8) & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255,
            alpha: 1)
    }

    static func hex(from color: NSColor) -> String {
        let rgb = color.usingColorSpace(.sRGB) ?? color
        return String(
            format: "#%02X%02X%02X",
            Int((rgb.redComponent * 255).rounded()),
            Int((rgb.greenComponent * 255).rounded()),
            Int((rgb.blueComponent * 255).rounded()))
    }
}

/// How one zone of the overlay is painted: flat colour, white on it, and an
/// outline around the ones a drop would fill. The user's opacity scales the
/// colour and leaves the text alone, which has to be read at any setting.
struct ZonePaint: Equatable {
    let fill: NSColor
    let ink: NSColor
    /// Nil for a zone that is not the target.
    let outline: NSColor?
    /// The line round the outline, so a white one is seen on a white desktop.
    let edge: NSColor?

    static let outlineWidth: CGFloat = 3

    init(tint: NSColor, opacity: CGFloat, target: Bool) {
        let strength = max(0, min(opacity, 1))
        // The zone colours all carry white. One the user picked may not.
        ink = Self.ink(on: tint)
        let away: NSColor = ink == .white ? .black : .white
        outline = target ? ink : nil
        edge = target ? away.withAlphaComponent(0.6) : nil
        guard !target else {
            fill = tint.withAlphaComponent(0.96 * strength)
            return
        }
        // The rest let some of the desktop through, and stand back from the
        // target in shade rather than in how well they read: away from the
        // ink, so that the small text holds over a white desktop too.
        fill = (tint.usingColorSpace(.sRGB)?.blended(withFraction: 0.25, of: away) ?? tint)
            .withAlphaComponent(0.88 * strength)
    }

    /// White, unless the colour is too light for large white text.
    static func ink(on tint: NSColor) -> NSColor {
        contrast(.white, tint) >= 3 ? .white : NSColor(srgbRed: 0.09, green: 0.09, blue: 0.09, alpha: 1)
    }

    /// WCAG's contrast ratio of two opaque colours.
    static func contrast(_ one: NSColor, _ other: NSColor) -> CGFloat {
        let (a, b) = (luminance(one), luminance(other))
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    private static func luminance(_ color: NSColor) -> CGFloat {
        guard let rgb = color.usingColorSpace(.sRGB) else { return 0 }
        func linear(_ value: CGFloat) -> CGFloat {
            value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(rgb.redComponent) + 0.7152 * linear(rgb.greenComponent)
            + 0.0722 * linear(rgb.blueComponent)
    }
}

/// Where a zone's labels go, in the zone's own space with y growing upward:
/// the number low on the left, its name under it, the fraction opposite.
struct ZoneLabels: Equatable {
    let numberSize: CGFloat
    let nameSize: CGFloat
    let inset: CGFloat
    /// The line the number stands on.
    let numberBaseline: CGFloat
    let nameBaseline: CGFloat
    /// Only where it would not run into anything.
    let showsFraction: Bool

    init(zone: CGSize, named: Bool, numbered: Bool) {
        let short = min(zone.width, zone.height)
        // Scaled to the zone, so a narrow column does not get a number wider
        // than it is.
        numberSize = min(88, max(22, short * 0.34))
        nameSize = min(24, max(13, short * 0.09))
        inset = min(18, max(6, short * 0.08))
        nameBaseline = inset + 4
        numberBaseline = named ? nameBaseline + nameSize + inset * 0.6 : inset + 4
        showsFraction = numbered && zone.width >= 260 && zone.height >= 90
    }
}
