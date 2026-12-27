import SwiftUI

/// A screen drawn as the zones on it, and above it where each of them begins
/// and ends, in the units its resolution is given in.
struct ZoneBoard: View {
    let zones: [ZoneRect]
    let screen: CGSize
    let height: CGFloat
    /// How tall a screen that stands upright is drawn.
    var portraitHeight: CGFloat = 400
    /// Said in place of the zones where there are none.
    let empty: LocalizedStringResource
    var numeral: CGFloat = 56
    /// The space a window keeps from the edge of its zone, in points on the
    /// real screen.
    var gap: Double = 0
    /// The keys and the tooltip of a zone, by its number.
    var keys: (Int) -> [String] = { _ in [] }
    var help: (Int, ZoneRect) -> String = { _, _ in "" }

    /// From the frame's edge to the zones, its border included.
    private static let inset: CGFloat = 4
    /// The least a zone is drawn in from its edge, so that two of them never
    /// merge into one shape.
    private static let separation: CGFloat = 3
    private static let digit: CGFloat = 6.7

    private func canvas(in width: CGFloat) -> CGSize {
        ZoneDrawing.canvas(for: screen, width: width, height: height, portraitHeight: portraitHeight)
    }

    var body: some View {
        GeometryReader { geo in
            let size = canvas(in: geo.size.width)
            VStack(alignment: .leading, spacing: 0) {
                ruler(track: size.width - 2 * (Self.inset + Self.separation))
                    .padding(.horizontal, Self.inset + Self.separation)
                picture(CGSize(width: size.width - 2 * Self.inset, height: size.height - 2 * Self.inset))
                    .padding(Self.inset)
                    .well(radius: Ink.radius)
            }
            .frame(width: size.width)
            .frame(maxWidth: .infinity)
        }
        .frame(height: canvas(in: .infinity).height + 20)
    }

    private func ruler(track: CGFloat) -> some View {
        let labels = ZoneDrawing.ruler(for: zones, width: screen.width, track: track, digit: Self.digit)
        return ZStack(alignment: .topLeading) {
            ForEach(labels, id: \.value) { label in
                Text(verbatim: "\(label.value)")
                    .font(.system(size: 11, design: .monospaced))
                    .muted()
                    .fixedSize()
                    .offset(x: label.x)
            }
        }
        .frame(width: max(track, 0), height: 20, alignment: .topLeading)
    }

    private func picture(_ size: CGSize) -> some View {
        // To scale: the gap shrunk by the same factor as the screen.
        let edge = max(gap * size.width / max(screen.width, 1), Self.separation)
        return ZStack(alignment: .topLeading) {
            ForEach(Array(zones.enumerated()), id: \.offset) { index, zone in
                let frame = ZoneDrawing.frame(zone, in: size, edge: edge)
                ZoneTile(number: index + 1, name: zone.name, keys: keys(index + 1), size: frame.size, numeral: numeral)
                    .help(help(index + 1, zone))
                    .offset(x: frame.minX, y: frame.minY)
            }
            if zones.isEmpty {
                Text(empty)
                    .font(.system(size: 13))
                    .muted()
                    .multilineTextAlignment(.center)
                    .padding(24)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(width: max(size.width, 0), height: max(size.height, 0), alignment: .topLeading)
    }
}
