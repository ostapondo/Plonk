import SwiftUI

/// The main screen with its zones in their own colours, and the points where
/// one column ends and the next begins above it.
struct HomeBoard: View {
    let zones: [ZoneRect]
    /// The width of the screen in points.
    let width: CGFloat

    /// A column edge: the point it is at, and the same as a fraction.
    struct Tick: Equatable {
        let point: Int
        let at: Double
    }

    /// Every edge a zone starts or ends on. One too close to the last that was
    /// kept is left out rather than printed over it; the two ends always stay.
    static func ticks(zones: [ZoneRect], width: CGFloat) -> [Tick] {
        let edges = Set(zones.flatMap { [$0.x, $0.x + $0.w] }.map { Int(($0 * width).rounded()) }).sorted()
        guard let first = edges.first, let last = edges.last, first < last, width > 0 else { return [] }
        let ticks = edges.map { Tick(point: $0, at: Double($0) / width) }
        var kept: [Tick] = [ticks[0]]
        for tick in ticks.dropFirst().dropLast()
        where tick.at - kept[kept.count - 1].at >= 0.14 && ticks[ticks.count - 1].at - tick.at >= 0.14 {
            kept.append(tick)
        }
        return kept + [ticks[ticks.count - 1]]
    }

    var body: some View {
        VStack(spacing: 0) {
            ruler.padding(.horizontal, 7)
            GeometryReader { geo in
                ZStack(alignment: .topLeading) {
                    ForEach(Array(zones.enumerated()), id: \.offset) { index, zone in
                        tile(index, zone, in: geo.size)
                    }
                    if zones.isEmpty {
                        Text(.homeEdgeSnapping)
                            .font(.system(size: 13))
                            .muted()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
            .padding(4)
            .frame(height: 200)
            .well(radius: Ink.radius)
        }
        .accessibilityHidden(true)
    }

    private var ruler: some View {
        let ticks = Self.ticks(zones: zones, width: width)
        return GeometryReader { geo in
            ForEach(Array(ticks.enumerated()), id: \.offset) { index, tick in
                Text(verbatim: "\(tick.point)")
                    .font(.system(size: 11, design: .monospaced))
                    .muted()
                    .fixedSize()
                    .frame(width: 0, alignment: index == 0 ? .leading : index == ticks.count - 1 ? .trailing : .center)
                    .offset(x: tick.at * geo.size.width)
            }
        }
        .frame(height: 20)
    }

    private func tile(_ index: Int, _ zone: ZoneRect, in size: CGSize) -> some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(Ink.zone(index))
            .overlay(alignment: .bottomLeading) {
                Text(verbatim: "\(index + 1)")
                    .font(.system(size: 40, weight: .medium))
                    .kerning(-0.8)
                    .minimumScaleFactor(0.3)
                    .lineLimit(1)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
            }
            .padding(3)
            .frame(width: zone.w * size.width, height: zone.h * size.height)
            .offset(x: zone.x * size.width, y: zone.y * size.height)
    }
}
