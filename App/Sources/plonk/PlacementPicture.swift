import SwiftUI

/// A screen at the size of an icon with the place a shortcut sends a window to
/// filled in, and the zones around it outlined. Without a target the whole set
/// is what the shortcut applies, so all of it is filled, and more faintly.
struct PlacementPicture: View {
    let zones: [ZoneRect]
    var target: Int?

    private static let size = CGSize(width: 34, height: 21)

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 3).strokeBorder(Ink.line)
            ForEach(Array(zones.enumerated()), id: \.offset) { index, zone in
                let frame = ZoneDrawing.frame(zone, in: Self.size, edge: 1.25)
                shape(index)
                    .frame(width: frame.width, height: frame.height)
                    .offset(x: frame.minX, y: frame.minY)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .accessibilityHidden(true)
    }

    @ViewBuilder private func shape(_ index: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: 1.5)
        if target == nil {
            shape.fill(Ink.tertiary.opacity(0.45))
        } else if index == target {
            shape.fill(Ink.tertiary.opacity(0.75))
        } else {
            shape.strokeBorder(Ink.line, lineWidth: 0.75)
        }
    }
}
