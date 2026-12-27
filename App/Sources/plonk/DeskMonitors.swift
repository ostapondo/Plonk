import SwiftUI

// A workspace drawn as the desk it rebuilds: one bar per monitor, each window
// in its place inside it, coloured by the zone it lands in.
//
// The zone number is not stored — a workspace saves frames — so it is read back
// off the geometry against whatever set that screen is running now. A window
// that matches no zone stays grey: the picture is allowed to say "not a zone",
// and is not allowed to make a number up.

struct DeskMonitors: View {
    @ObservedObject var model: AppModel
    let items: [WorkspaceItem]

    /// The monitors this desk touches, in display order. A window saved without
    /// a screen belongs to the main one, which is where it will be put back.
    private var screens: [Int] {
        Set(items.map { $0.screen ?? 0 }).sorted()
    }

    var body: some View {
        HStack(spacing: 8) {
            if screens.isEmpty { Color.clear.well(radius: 8) }
            ForEach(screens, id: \.self) { monitor($0) }
        }
        .accessibilityHidden(true)
    }

    private func monitor(_ screen: Int) -> some View {
        let windows = items.filter { ($0.screen ?? 0) == screen }
        let set = model.zones(onScreen: screen)
        return GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                ForEach(Array(windows.enumerated()), id: \.offset) { _, window in
                    tile(window, set: set, in: geo.size)
                }
            }
        }
        .padding(4)
        .well(radius: 8)
    }

    private func tile(_ window: WorkspaceItem, set: [ZoneRect], in size: CGSize) -> some View {
        let frame = FracRect(window.x, window.y, window.w, window.h)
        let zone = ZoneGeometry.nearest(to: frame, in: set)
        return RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(zone.map { Ink.zone($0) } ?? Ink.switchOff)
            .frame(
                width: max(window.w * size.width - 3, 2),
                height: max(window.h * size.height - 3, 2)
            )
            .offset(x: window.x * size.width + 1.5, y: window.y * size.height + 1.5)
    }
}
