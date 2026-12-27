import SwiftUI

// What the canvas looks like: a zone, the round handle on a divider, and where
// those handles go. Split out from ZoneCanvas so the editing half of the same
// view keeps its file under the length limit; nothing here decides anything.

extension ZoneCanvas {
    static let tile = RoundedRectangle(cornerRadius: 10, style: .continuous)

    /// Flat, white on the zone's own colour, as the drag overlay paints it.
    /// The labels stay in the middle: the editor's panel covers the bottom.
    func zoneView(_ z: ZoneRect, index: Int, shown: [ZoneRect], size: CGSize) -> some View {
        ZStack {
            Self.tile.fill(Ink.zone(index).opacity(0.8))
            // The outline keeps two zones apart where there is no gap.
            Self.tile.strokeBorder(.white.opacity(0.25))
            VStack(spacing: 2) {
                Text(verbatim: "\(index + 1)").font(.system(size: 40, weight: .medium))
                if let name = z.name {
                    Text(name).font(.system(size: 17, weight: .medium)).lineLimit(1)
                }
                Text(verbatim: "\(Int(z.w * size.width)) × \(Int(z.h * size.height))")
                    .font(.system(size: 13, design: .monospaced))
            }
            .foregroundStyle(.white)
        }
        .overlay(alignment: .topTrailing) {
            if shown.count > 1 {
                Button {
                    onChange(ZoneGeometry.removeAndHeal(shown, at: index))
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Ink.onProminent)
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(Ink.prominent))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .padding(10)
                .accessibilityLabel(Text(.zoneEditorDeleteZone(index + 1)))
            }
        }
    }

    func dividerHandle(_ handle: (point: CGPoint, vertical: Bool)) -> some View {
        Circle()
            .fill(Ink.prominent)
            .frame(width: 26, height: 26)
            .overlay(
                Image(systemName: handle.vertical ? "pause.fill" : "equal")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Ink.onProminent)
            )
            .position(handle.point)
            .allowsHitTesting(false)
    }

    func dividerHandles(in shown: [ZoneRect], size: CGSize) -> [(point: CGPoint, vertical: Bool)] {
        var handles: [(point: CGPoint, vertical: Bool)] = []
        for (i, a) in shown.enumerated() {
            for (j, b) in shown.enumerated() where j != i {
                if abs((a.x + a.w) - b.x) < 0.001 {
                    let y0 = max(a.y, b.y)
                    let y1 = min(a.y + a.h, b.y + b.h)
                    if y1 - y0 > 0.02 {
                        handles.append((CGPoint(x: (a.x + a.w) * size.width, y: (y0 + y1) / 2 * size.height), true))
                    }
                }
                if abs((a.y + a.h) - b.y) < 0.001 {
                    let x0 = max(a.x, b.x)
                    let x1 = min(a.x + a.w, b.x + b.w)
                    if x1 - x0 > 0.02 {
                        handles.append((CGPoint(x: (x0 + x1) / 2 * size.width, y: (a.y + a.h) * size.height), false))
                    }
                }
            }
        }
        return handles
    }
}
