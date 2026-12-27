import SwiftUI

/// A set drawn small, with nothing on it: a picture beside its name. In the
/// zones' own colours where it is the one being looked at, plain elsewhere.
struct ZoneShape: View {
    let zones: [ZoneRect]
    var coloured = true
    /// Between two zones.
    var spacing: CGFloat = 2
    var radius: CGFloat = 2

    var body: some View {
        GeometryReader { geo in
            ForEach(Array(zones.enumerated()), id: \.offset) { index, zone in
                let frame = ZoneDrawing.frame(zone, in: geo.size, edge: spacing / 2)
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(coloured ? Ink.zone(index) : Ink.tertiary)
                    .frame(width: frame.width, height: frame.height)
                    .offset(x: frame.minX, y: frame.minY)
            }
        }
        .accessibilityHidden(true)
    }
}
