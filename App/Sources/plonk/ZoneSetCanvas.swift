import SwiftUI

// The set a screen is on, drawn as the screen: each zone in its colour with its
// number, its name when it has one, and the keys that send a window there.
// Above it, where the zones begin and end.

struct ZoneSetCanvas: View {
    @ObservedObject var model: AppModel
    let screen: Int
    @Environment(\.narrowWindow) private var narrow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// From the frame's edge to the zones, its border included.
    private let inset: CGFloat = 4
    /// The least a zone is drawn in from its edge, so that two of them never
    /// merge into one shape.
    private let separation: CGFloat = 3
    private let digit: CGFloat = 6.7

    private var zones: [ZoneRect] { model.zones(onScreen: screen) }
    /// The gap the set on this screen keeps, in points on the real screen.
    private var gap: Double { model.config.zoneGap(forSet: model.assignedZoneSet(onScreen: screen)) }

    private var height: CGFloat {
        ZoneDrawing.canvas(for: model.screenSize(screen), width: .infinity, height: narrow ? 296 : 248).height
    }

    var body: some View {
        GeometryReader { geo in
            let size = ZoneDrawing.canvas(for: model.screenSize(screen), width: geo.size.width, height: height)
            VStack(alignment: .leading, spacing: 0) {
                ruler(track: size.width - 2 * (inset + separation))
                    .padding(.horizontal, inset + separation)
                picture(CGSize(width: size.width - 2 * inset, height: size.height - 2 * inset))
                    .padding(inset)
                    .well(radius: Ink.radius)
            }
            .frame(width: size.width)
            .frame(maxWidth: .infinity)
        }
        .frame(height: height + 20)
        .animation(reduceMotion ? nil : .timingCurve(0.22, 1, 0.36, 1, duration: 0.32), value: zones)
    }

    private func ruler(track: CGFloat) -> some View {
        let labels = ZoneDrawing.ruler(
            for: zones, width: model.screenSize(screen).width, track: track, digit: digit)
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
        ZStack(alignment: .topLeading) {
            ForEach(Array(zones.enumerated()), id: \.offset) { index, zone in
                tile(index, zone, in: size)
            }
            if zones.isEmpty {
                Text(.zoneSetEdgeHint)
                    .font(.system(size: 13))
                    .muted()
                    .multilineTextAlignment(.center)
                    .padding(24)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(width: max(size.width, 0), height: max(size.height, 0), alignment: .topLeading)
    }

    private func tile(_ index: Int, _ zone: ZoneRect, in size: CGSize) -> some View {
        // To scale: the points a window is kept in on every side, shrunk by
        // the same factor as the screen.
        let edge = max(gap * size.width / max(model.screenSize(screen).width, 1), separation)
        let frame = CGSize(
            width: max(zone.w * size.width - 2 * edge, 1), height: max(zone.h * size.height - 2 * edge, 1))
        return ZoneTile(number: index + 1, name: zone.name, keys: keys(index + 1), size: frame)
            .help(help(index + 1, zone))
            .offset(x: zone.x * size.width + edge, y: zone.y * size.height + edge)
    }

    /// What is bound to the zone now. Nothing while shortcuts are off, when
    /// pressing them does nothing.
    private func keys(_ number: Int) -> [String] {
        guard model.config.hotkeysEnabled, let action = HotkeyAction(rawValue: "zone\(number)") else { return [] }
        return model.hotkeyParts[action.rawValue] ?? []
    }

    /// The zone by the numbers an agent addresses it with, and the space a
    /// window in it keeps.
    private func help(_ number: Int, _ zone: ZoneRect) -> String {
        let title = zone.name.map { String(localized: .shortcutZoneNamed(number, $0)) }
        return String(
            localized: .zoneSetZoneFacts(
                title ?? String(localized: .shortcutZone(number)), ZoneDrawing.fraction(zone), Int(gap)))
    }
}

private struct ZoneTile: View {
    let number: Int
    let name: String?
    let keys: [String]
    let size: CGSize

    var body: some View {
        let layout = ZoneDrawing.tile(size, keys: keysWidth, digits: String(number).count)
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(Ink.zone(number - 1))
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
        .foregroundStyle(.white)
        // The digits stand on the padding, not on the line's descent.
        .padding(.bottom, -layout.numeral * 0.2)
    }
}
