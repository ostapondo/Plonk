import CoreGraphics

// The arithmetic behind the pictures on the Zones page: what the ruler says,
// how big a screen is drawn, what fits on a zone and how many sets fit on a
// line. Kept out of the views so it can be tested.

enum ZoneDrawing {
    // MARK: - Ruler

    struct RulerLabel: Equatable {
        let value: Int
        /// The label's leading edge, from the start of the track.
        let x: CGFloat
    }

    /// Where the zones begin and end across the screen, in the units its
    /// resolution is given in, with the screen's own two edges.
    static func rulerValues(for zones: [ZoneRect], width: CGFloat) -> [Int] {
        let edges: [Double] = [0, 1] + zones.map(\.x) + zones.map { $0.x + $0.w }
        return Set(edges.map { Int(($0.clamped(to: 0...1) * Double(width)).rounded()) }).sorted()
    }

    /// The same values laid along a track. The first keeps inside the start,
    /// the last inside the end, the rest sit centred on their line, and one
    /// that would run into a neighbour is left out. The ends always stay.
    static func ruler(
        for zones: [ZoneRect], width: CGFloat, track: CGFloat, digit: CGFloat, spacing: CGFloat = 8
    ) -> [RulerLabel] {
        let values = rulerValues(for: zones, width: width)
        guard width > 0, let last = values.last, values.count > 1 else { return [] }
        func size(_ value: Int) -> CGFloat { digit * CGFloat(String(value).count) }
        let end = RulerLabel(value: last, x: track - size(last))
        var labels = [RulerLabel(value: 0, x: 0)]
        for value in values.dropFirst().dropLast() {
            let x = CGFloat(value) / width * track - size(value) / 2
            let previous = labels[labels.count - 1]
            guard x >= previous.x + size(previous.value) + spacing, x + size(value) + spacing <= end.x else { continue }
            labels.append(RulerLabel(value: value, x: x))
        }
        return labels + [end]
    }

    // MARK: - Screens

    /// The frame a set is drawn in. A landscape screen takes the width there
    /// is, because its zones need room for their labels; a portrait one keeps
    /// its shape and is drawn taller, or every zone on it would look wide.
    static func canvas(for screen: CGSize, width: CGFloat, height: CGFloat, portraitHeight: CGFloat = 400) -> CGSize {
        guard screen.height > screen.width, screen.width > 0 else { return CGSize(width: width, height: height) }
        return CGSize(width: min(portraitHeight * screen.width / screen.height, width), height: portraitHeight)
    }

    /// A screen in its own proportions, as large as fits in `box`.
    static func fit(_ screen: CGSize, in box: CGSize) -> CGSize {
        guard screen.width > 0, screen.height > 0 else { return box }
        let scale = min(box.width / screen.width, box.height / screen.height)
        return CGSize(width: screen.width * scale, height: screen.height * scale)
    }

    /// How many cards go side by side before they are too narrow for a name.
    static func columns(for count: Int, in width: CGFloat, minimum: CGFloat, spacing: CGFloat) -> Int {
        guard width.isFinite else { return max(1, count) }
        return max(1, min(count, Int((width + spacing) / (minimum + spacing))))
    }

    // MARK: - A zone

    /// Where a zone goes in a picture of its screen, drawn in by `edge` on every
    /// side and never so small that it disappears.
    static func frame(_ zone: ZoneRect, in size: CGSize, edge: CGFloat) -> CGRect {
        CGRect(
            x: zone.x * size.width + edge, y: zone.y * size.height + edge,
            width: max(zone.w * size.width - 2 * edge, 1), height: max(zone.h * size.height - 2 * edge, 1))
    }

    struct Tile: Equatable {
        let padding: CGFloat
        let numeral: CGFloat
        let showsKeys: Bool
    }

    /// The numeral shrinks with the zone, and further to make room for the keys
    /// above it, down to where it would stop being the first thing read. In a
    /// zone smaller than that the keys are left out.
    static func tile(_ size: CGSize, keys: CGFloat, digits: Int = 1, numeral: CGFloat = 56) -> Tile {
        let padding: CGFloat = min(size.width, size.height) < 72 ? 6 : 13
        let digit = 0.62 * CGFloat(max(digits, 1))
        let inner = CGSize(width: size.width - 2 * padding, height: size.height - 2 * padding)
        let largest = max(min(numeral, inner.height, inner.width / digit), 11)
        guard keys > 0, inner.width >= keys, inner.height >= capHeight else {
            return Tile(padding: padding, numeral: largest, showsKeys: false)
        }
        if inner.width >= keys + padding + largest * digit {
            return Tile(padding: padding, numeral: largest, showsKeys: true)
        }
        let below = min(largest, inner.height - capHeight - 4)
        return Tile(padding: padding, numeral: below >= 24 ? below : largest, showsKeys: below >= 24)
    }

    private static let capHeight: CGFloat = 20

    /// "0.6 × 1", the share of the screen a zone takes, as an agent sends it.
    /// Two decimals, and no trailing zeros to read past.
    static func fraction(_ zone: ZoneRect) -> String {
        func trim(_ value: Double) -> String {
            let hundredths = Int((value * 100).rounded())
            let decimals = hundredths % 100
            guard decimals != 0 else { return "\(hundredths / 100)" }
            let digits = decimals % 10 == 0 ? "\(decimals / 10)" : decimals < 10 ? "0\(decimals)" : "\(decimals)"
            return "\(hundredths / 100).\(digits)"
        }
        return "\(trim(zone.w)) × \(trim(zone.h))"
    }

    // MARK: - The line of sets

    /// Which sets are drawn on a line of `available`, in their own order; the
    /// rest go into a menu as wide as `menu`. The active one is always drawn,
    /// even where it is wider than the line.
    static func visible(
        _ widths: [CGFloat], active: Int?, available: CGFloat, menu: CGFloat, spacing: CGFloat
    ) -> [Int] {
        let all = Array(widths.indices)
        let whole = widths.reduce(0, +) + spacing * CGFloat(max(widths.count - 1, 0))
        guard whole > available else { return all }
        var shown = active.map { [$0] } ?? []
        var used = menu + (active.map { widths[$0] + spacing } ?? 0)
        for index in all where index != active {
            used += widths[index] + spacing
            guard used <= available else { break }
            shown.append(index)
        }
        return shown.sorted()
    }
}
