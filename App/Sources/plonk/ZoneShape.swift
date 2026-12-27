import SwiftUI

/// A set drawn small, with nothing on it: a picture beside its name.
struct ZoneShape: View {
    let zones: [ZoneRect]
    var coloured = true
    var spacing: CGFloat = 2
    var radius: CGFloat = 2

    var body: some View {
        GeometryReader { geo in
            ForEach(Array(zones.enumerated()), id: \.offset) { index, zone in
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(coloured ? Ink.zone(index) : Ink.tertiary)
                    .frame(
                        width: max(zone.w * geo.size.width - spacing, 1),
                        height: max(zone.h * geo.size.height - spacing, 1)
                    )
                    .offset(x: zone.x * geo.size.width + spacing / 2, y: zone.y * geo.size.height + spacing / 2)
            }
        }
        .accessibilityHidden(true)
    }
}
