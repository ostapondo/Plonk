import AppKit

// Menu bar glyph: a cube, seen from a corner. At rest it is a template, so the
// menu bar inks it for light, dark and pressed on its own. Awake it has colour
// and cannot be one; the dark lines around its faces are what keep it readable
// on either bar.
enum StatusIcon {
    static let size = NSSize(width: 18, height: 20)

    static func image(for cube: StatusIconState.Cube) -> NSImage {
        switch cube {
        case .ready: return ready
        case .held: return held
        case .awake: return awake
        case .lidClosed: return awakeLidClosed
        }
    }

    static let ready = template(strength: 1)
    /// Faint rather than coloured: asked for, and not happening.
    static let held = template(strength: 0.4)
    static let awake = lit([rgb(0xFFDB4D), rgb(0xF2731A), rgb(0xFCA829)])
    /// Red on the two faces to the left: another state at a glance, not
    /// another shade of the same one.
    static let awakeLidClosed = lit([rgb(0xCC2933), rgb(0x6B0819), rgb(0xFCA829)])

    private static func template(strength: CGFloat) -> NSImage {
        let image = NSImage(size: size, flipped: true) { _ in
            for (path, share) in zip(faces(), [0.55, 1, 0.8] as [CGFloat]) {
                NSColor.black.withAlphaComponent(share * strength).setFill()
                path.fill()
            }
            // The gaps between the faces are cut out, so the bar shows there.
            NSGraphicsContext.current?.compositingOperation = .destinationOut
            NSColor.black.setStroke()
            for path in faces() {
                path.lineWidth = 6 * scale
                path.stroke()
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    /// Never a template, or the menu bar would flatten it back to one ink.
    private static func lit(_ colours: [NSColor]) -> NSImage {
        let image = NSImage(size: size, flipped: true) { _ in
            for (path, colour) in zip(faces(), colours) {
                colour.setFill()
                path.fill()
                rgb(0x2A1204).setStroke()
                path.lineWidth = 5 * scale
                path.stroke()
            }
            return true
        }
        image.isTemplate = false
        return image
    }

    /// The cube is drawn on a 100 by 112 grid.
    private static let scale = size.width / 100

    /// Top, left, right.
    private static func faces() -> [NSBezierPath] {
        [
            [(12, 34), (50, 12), (88, 34), (50, 56)],
            [(12, 34), (50, 56), (50, 100), (12, 78)],
            [(88, 34), (50, 56), (50, 100), (88, 78)],
        ].map { (corners: [(CGFloat, CGFloat)]) in
            let path = NSBezierPath()
            let points = corners.map { NSPoint(x: $0.0 * scale, y: $0.1 * scale) }
            path.move(to: points[0])
            points.dropFirst().forEach { path.line(to: $0) }
            path.close()
            path.lineJoinStyle = .round
            return path
        }
    }

    private static func rgb(_ hex: Int) -> NSColor {
        NSColor(
            srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}
