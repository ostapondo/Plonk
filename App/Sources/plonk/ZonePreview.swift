import SwiftUI

/// The main screen with its zones on it, at the size of a postcard. Drawn from
/// the same fractions the overlay uses, so it is a picture of the real layout.
struct ZonePreview: View {
    let zones: [ZoneRect]
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                ForEach(0..<3, id: \.self) { _ in
                    Circle().fill(Color.secondary.opacity(0.4)).frame(width: 4, height: 4)
                }
                Spacer()
            }
            .padding(.horizontal, 8)
            .frame(height: 15)
            .background(Ink.raised(scheme))
            GeometryReader { geo in
                ZStack(alignment: .topLeading) {
                    ForEach(Array(zones.enumerated()), id: \.offset) { index, zone in
                        tile(index: index, zone: zone, in: geo.size)
                    }
                    if zones.isEmpty {
                        Text(.homeEdgeSnapping)
                            .font(.caption)
                            .muted()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
            .padding(6)
        }
        .background(
            RoundedRectangle(cornerRadius: Ink.insetRadius, style: .continuous)
                .fill(Ink.raised(scheme).opacity(0.5))
        )
        .clipShape(RoundedRectangle(cornerRadius: Ink.insetRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Ink.insetRadius, style: .continuous).strokeBorder(Ink.stroke(scheme)))
    }

    /// Zone two is drawn as the drop target, so the picture shows what the
    /// overlay looks like mid-drag rather than a set of empty boxes.
    private func tile(index: Int, zone: ZoneRect, in size: CGSize) -> some View {
        let lit = index == 1
        let width = max(size.width * zone.w - 5, 1)
        let height = max(size.height * zone.h - 5, 1)
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        return
            shape
            .fill(lit ? Ink.raised(scheme) : Ink.card(scheme))
            .overlay(
                shape.strokeBorder(
                    lit ? Ink.controlTint(scheme) : Ink.stroke(scheme),
                    lineWidth: lit ? 1.5 : 1)
            )
            .overlay(number(index + 1, lit: lit))
            .frame(width: width, height: height)
            .offset(x: size.width * zone.x + 2.5, y: size.height * zone.y + 2.5)
    }

    private func number(_ value: Int, lit: Bool) -> some View {
        Text("\(value)")
            .font(.system(size: 11, weight: .medium).monospacedDigit())
            .foregroundStyle(lit ? Ink.controlTint(scheme) : Color.secondary)
    }
}
