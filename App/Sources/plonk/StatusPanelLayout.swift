import CoreGraphics

// How big the panel is and where it goes. The panel is as tall as what is on
// it until that would run off the screen; then the lists scroll.

struct StatusPanelLayout: Equatable {
    static let width: CGFloat = 320
    static let padding: CGFloat = 12
    static let grantHeight: CGFloat = 32
    static let headerHeight: CGFloat = 30
    static let setHeight: CGFloat = 36
    static let workspaceHeight: CGFloat = 32
    static let tileHeight: CGFloat = 56
    /// Above and below the sets, and the workspaces.
    static let sectionPadding: CGFloat = 8
    /// The line saying a screen snaps to its edges, in place of the zones.
    static let edgeNoteHeight: CGFloat = 56

    /// Rows showing at once. A half shows that there is more to scroll to.
    let setRows: CGFloat
    let workspaceRows: CGFloat
    let canvasHeight: CGFloat
    let height: CGFloat

    init(_ content: StatusPanelContent, available: CGFloat) {
        let sets = content.zones?.sets.count ?? 0
        let allSetRows = (sets + StatusPanelContent.setsPerRow - 1) / StatusPanelContent.setsPerRow
        let edges = content.zones?.zones.isEmpty == true
        var setRows = Self.shown(allSetRows, limit: 2)
        var workspaceRows = Self.shown(content.workspaces.count, limit: 5)
        var canvas: CGFloat = edges ? Self.edgeNoteHeight : 168

        func total() -> CGFloat {
            var height = 2 * Self.padding + CGFloat(content.grants.count) * Self.grantHeight
            if content.zones != nil {
                height += Self.headerHeight + canvas + setRows * Self.setHeight + 2 * Self.sectionPadding
            }
            if !content.workspaces.isEmpty {
                height += workspaceRows * Self.workspaceHeight + 2 * Self.sectionPadding
                if content.zones != nil { height += 1 }
            }
            if !content.tiles.isEmpty { height += Self.tileHeight + 4 }
            return height
        }
        // The longest list gives way first, the drawing of the screen last.
        while total() > available, workspaceRows > 1.5 { workspaceRows = max(workspaceRows.rounded(.up) - 1.5, 1.5) }
        while total() > available, setRows > 1.5 { setRows -= 1 }
        if !edges, total() > available { canvas = max(canvas - (total() - available), 72) }

        self.setRows = setRows
        self.workspaceRows = workspaceRows
        canvasHeight = canvas
        height = total()
    }

    private static func shown(_ count: Int, limit: Int) -> CGFloat {
        count > limit ? CGFloat(limit) + 0.5 : CGFloat(count)
    }
}

/// All in AppKit's screen coordinates: y grows upward.
enum StatusPanelPlacement {
    /// Below the menu bar, and from any other edge of the screen.
    static let gap: CGFloat = 6
    static let margin: CGFloat = 8
    /// How far the panel reaches past the icon's right edge.
    static let overhang: CGFloat = 16

    static func top(under icon: CGRect, visible: CGRect) -> CGFloat {
        min(icon.minY, visible.maxY) - gap
    }

    static func available(under icon: CGRect, visible: CGRect) -> CGFloat {
        top(under: icon, visible: visible) - visible.minY - margin
    }

    static func frame(size: CGSize, under icon: CGRect, visible: CGRect) -> CGRect {
        let right = max(visible.maxX - margin - size.width, visible.minX + margin)
        let x = (icon.maxX + overhang - size.width).clamped(to: (visible.minX + margin)...right)
        return CGRect(
            x: x, y: top(under: icon, visible: visible) - size.height,
            width: size.width, height: size.height)
    }

    /// Which screen's icon was pressed, and where it is. Every menu bar draws
    /// the icon but the button only knows of one, so a click elsewhere is
    /// placed by the pointer. No pointer means the keyboard or VoiceOver.
    static func icon(button: CGRect?, pointer: CGPoint?, screens: [CGRect]) -> (screen: Int, frame: CGRect)? {
        guard !screens.isEmpty else { return nil }
        // A pointer below the menu bar pressed nothing in it.
        if let pointer, let screen = screens.firstIndex(where: { holds($0, pointer) }),
            pointer.y > screens[screen].maxY - 48
        {
            if let button, holds(button.insetBy(dx: -2, dy: -2), pointer) { return (screen, button) }
            let size = button?.size ?? CGSize(width: 28, height: 24)
            return (
                screen,
                CGRect(
                    x: pointer.x - size.width / 2, y: screens[screen].maxY - size.height,
                    width: size.width, height: size.height)
            )
        }
        if let button {
            let centre = CGPoint(x: button.midX, y: button.midY)
            return (screens.firstIndex { holds($0, centre) } ?? 0, button)
        }
        return (0, CGRect(x: screens[0].maxX - 28, y: screens[0].maxY - 24, width: 28, height: 24))
    }

    /// A press on the icon is the icon's to answer, not a click outside.
    static func isOnIcon(_ point: CGPoint, icon: CGRect) -> Bool {
        // A little over: the menu bar can be taller than the button in it.
        icon.insetBy(dx: 0, dy: -8).contains(point)
    }

    /// As far out as the icon can reach when its place was taken from the
    /// pointer: half its width either way.
    static func isBesideIcon(_ point: CGPoint, icon: CGRect) -> Bool {
        isOnIcon(point, icon: icon.insetBy(dx: -icon.width / 2, dy: 0))
    }

    /// The pointer on a screen's top row reports y == maxY, which
    /// `CGRect.contains` leaves out.
    private static func holds(_ rect: CGRect, _ point: CGPoint) -> Bool {
        point.x >= rect.minX && point.x < rect.maxX && point.y > rect.minY && point.y <= rect.maxY
    }
}
