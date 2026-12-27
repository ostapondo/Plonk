import AppKit

struct ShotWindowTargets {
    enum Target: Equatable {
        case desktop
        case blocked
        case window(CGWindowID)
    }

    struct Entry {
        let id: CGWindowID
        let bounds: CGRect
        var isSelectable: Bool
    }

    private var frontToBack: [Entry]

    init(frontToBack: [Entry]) {
        self.frontToBack = frontToBack
    }

    init(windows: [WindowServer.Window]) {
        frontToBack = windows.map {
            Entry(
                id: $0.id, bounds: $0.bounds,
                isSelectable: $0.level == NSWindow.Level.normal.rawValue
                    && $0.bounds.width >= WindowServer.minimumSide && $0.bounds.height >= WindowServer.minimumSide)
        }
    }

    mutating func exclude(_ id: CGWindowID) {
        // The frozen display image still shows this window occluding what's behind it.
        guard let index = frontToBack.firstIndex(where: { $0.id == id }) else { return }
        frontToBack[index].isSelectable = false
    }

    func selected(_ ids: Set<CGWindowID>) -> [Entry] {
        frontToBack.reversed().filter { $0.isSelectable && ids.contains($0.id) }
    }

    func highlights(for ids: Set<CGWindowID>, on display: CGRect) -> [CGRect] {
        selected(ids).compactMap { localBounds(of: $0, on: display) }
    }

    // The point is local to the canvas. Display and window frames use CG space.
    func target(at point: CGPoint, from display: CGRect) -> Target? {
        guard CGRect(origin: .zero, size: display.size).contains(point) else { return nil }
        if let window = frontWindow(at: point, from: display) {
            return window.isSelectable ? .window(window.id) : .blocked
        }
        return .desktop
    }

    func highlight(at point: CGPoint, on display: CGRect) -> CGRect? {
        guard CGRect(origin: .zero, size: display.size).contains(point),
            let window = frontWindow(at: point, from: display), window.isSelectable
        else { return nil }
        return localBounds(of: window, on: display)
    }

    private func localBounds(of window: Entry, on display: CGRect) -> CGRect? {
        let clipped = window.bounds.intersection(display)
        guard !clipped.isEmpty else { return nil }
        return clipped.offsetBy(dx: -display.minX, dy: -display.minY)
    }

    private func frontWindow(at point: CGPoint, from display: CGRect) -> Entry? {
        let location = CGPoint(x: display.minX + point.x, y: display.minY + point.y)
        return frontToBack.first { $0.bounds.contains(location) }
    }
}
