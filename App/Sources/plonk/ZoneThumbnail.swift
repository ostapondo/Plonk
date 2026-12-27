import SwiftUI

/// A zone set at the size of an icon. In the zones' own colours where it is
/// the one being looked at, and plain everywhere else.
struct ZoneThumbnail: View {
    let zones: [ZoneRect]
    let size: CGSize
    var coloured = false
    var radius: CGFloat = 2

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(zones.enumerated()), id: \.offset) { index, zone in
                shape(index, zone)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .accessibilityHidden(true)
    }

    private func shape(_ index: Int, _ zone: ZoneRect) -> some View {
        let width: CGFloat = max(zone.w * size.width - 2, 1)
        let height: CGFloat = max(zone.h * size.height - 2, 1)
        let x: CGFloat = zone.x * size.width + 1
        let y: CGFloat = zone.y * size.height + 1
        return RoundedRectangle(cornerRadius: radius)
            .fill(coloured ? Ink.zone(index) : Ink.tertiary)
            .frame(width: width, height: height)
            .offset(x: x, y: y)
    }
}
