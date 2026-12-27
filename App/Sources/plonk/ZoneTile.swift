import SwiftUI

/// One zone drawn large enough to read: its flat colour, its number low on the
/// left with its name after it, and the keys that send a window there.
struct ZoneTile: View {
    let number: Int
    let name: String?
    var keys: [String] = []
    let size: CGSize
    /// The size the number is drawn at where there is room.
    var numeral: CGFloat = 56
    /// Cannot be used now: the color goes, the number stays readable.
    var idle = false

    var body: some View {
        let layout = ZoneDrawing.tile(size, keys: keysWidth, digits: String(number).count, numeral: numeral)
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(idle ? Ink.control : Ink.zone(number - 1))
            .overlay(alignment: .bottomLeading) { label(layout).padding(layout.padding) }
            .overlay(alignment: .topTrailing) {
                if layout.showsKeys { KeyCaps(parts: keys, onZone: true).padding(layout.padding) }
            }
            .frame(width: size.width, height: size.height)
            .clipped()
            .accessibilityElement(children: .combine)
    }

    /// A cap is 18 points wide, or its text and 8 more, with 2 between two.
    private var keysWidth: CGFloat {
        keys.reduce(0) { $0 + max(18, CGFloat($1.count) * 6.7 + 8) + 2 }
    }

    private func label(_ layout: ZoneDrawing.Tile) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(verbatim: "\(number)")
                .font(.system(size: layout.numeral, weight: .medium))
                .kerning(-layout.numeral * 0.02)
                .fixedSize()
            if let name {
                Text(name).font(.system(size: 13, weight: .medium)).lineLimit(1)
            }
        }
        .foregroundStyle(idle ? Ink.secondary : .white)
        // The digits stand on the padding, not on the line's descent.
        .padding(.bottom, -layout.numeral * 0.2)
    }
}
