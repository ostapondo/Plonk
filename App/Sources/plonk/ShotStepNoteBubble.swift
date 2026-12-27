import AppKit

final class ShotStepNoteBubble: NSView {
    static let preferredWidth: CGFloat = 216
    static let fontSize: CGFloat = 12
    static let lineHeight: CGFloat = 17
    private static let pointer: CGFloat = 7
    private static let leading: CGFloat = 8
    private static let trailing: CGFloat = 14
    private static let maximumTextWidth: CGFloat = 168
    private static let verticalPadding: CGFloat = 11
    private static let textTop: CGFloat = 5
    private static let gap: CGFloat = 9
    static let minimumHeight: CGFloat = 28

    let scroll = NSScrollView()
    private var placement: Placement?

    init(editor: NSTextView) {
        super.init(frame: .zero)
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        scroll.scrollerStyle = .overlay
        scroll.documentView = editor
        addSubview(scroll)
    }

    required init?(coder: NSCoder) { nil }
    override var isFlipped: Bool { true }

    struct Placement {
        let body: CGRect
        let pointerOnLeft: Bool
        let pointerCenter: CGFloat
        let pointerWidth: CGFloat

        var textWidth: CGFloat {
            min(
                ShotStepNoteBubble.maximumTextWidth,
                max(1, body.width - ShotStepNoteBubble.leading - ShotStepNoteBubble.trailing))
        }

        var frame: CGRect {
            CGRect(
                x: body.minX - (pointerOnLeft ? pointerWidth : 0), y: body.minY,
                width: body.width + pointerWidth, height: body.height)
        }
    }

    static func placement(badge: CGRect, clip: CGRect, height: CGFloat) -> Placement {
        let right = max(0, clip.maxX - badge.maxX - gap)
        let left = max(0, badge.minX - gap - clip.minX)
        let onRight = right >= preferredWidth || (left < preferredWidth && right >= left)
        let available = onRight ? right : left
        let maximum = max(0, min(preferredWidth, clip.width))
        let width = min(maximum, max(min(72, maximum), available))
        let x = (onRight ? badge.maxX + gap : badge.minX - gap - width)
            .clamped(to: clip.minX...(clip.maxX - width))
        let pointerWidth = min(pointer, width / 2)
        let lastTop = max(clip.minY, clip.maxY - minimumHeight)
        let y = (badge.midY - minimumHeight / 2).clamped(to: clip.minY...lastTop)
        let height = min(clip.maxY - y, max(minimumHeight, height + verticalPadding))
        let center = (badge.midY - y).clamped(to: min(7, height / 2)...max(height / 2, height - 7))
        return Placement(
            body: CGRect(
                x: x + (onRight ? pointerWidth : 0), y: y,
                width: width - pointerWidth, height: height),
            pointerOnLeft: onRight, pointerCenter: center, pointerWidth: pointerWidth)
    }

    func place(_ position: Placement, clip: CGRect, documentHeight: CGFloat) {
        placement = position
        frame = position.frame.offsetBy(dx: -clip.minX, dy: -clip.minY)
        let scrollFrame = CGRect(
            x: position.body.minX - position.frame.minX + Self.leading, y: Self.textTop,
            width: position.textWidth, height: max(1, position.body.height - Self.verticalPadding))
        if scroll.frame != scrollFrame { scroll.frame = scrollFrame }
        let height = max(scrollFrame.height, documentHeight)
        let size = CGSize(width: scrollFrame.width, height: height)
        if let editor = scroll.documentView, editor.frame.size != size { editor.setFrameSize(size) }
        scroll.hasVerticalScroller = documentHeight > scrollFrame.height
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let placement else { return }
        let width = bounds.width
        let height = bounds.height
        let edge = placement.pointerWidth
        let y = placement.pointerCenter
        let halfTip = max(0, min(4, (y - 1) / 2, (height - y) / 2))
        let radius = min(6, (width - edge) / 2, y - halfTip - 1, height - y - halfTip)
        guard radius > 0 else { return }
        let right = width - 0.5
        let bottom = height - 0.5
        let shape = NSBezierPath()
        shape.move(to: CGPoint(x: edge + radius, y: 1))
        shape.appendArc(from: CGPoint(x: right, y: 1), to: CGPoint(x: right, y: bottom), radius: radius)
        shape.appendArc(from: CGPoint(x: right, y: bottom), to: CGPoint(x: edge, y: bottom), radius: radius)
        shape.appendArc(from: CGPoint(x: edge, y: bottom), to: CGPoint(x: edge, y: y), radius: radius)
        shape.line(to: CGPoint(x: edge, y: y + halfTip))
        shape.line(to: CGPoint(x: min(1.5, edge), y: y))
        shape.line(to: CGPoint(x: edge, y: y - halfTip))
        shape.appendArc(from: CGPoint(x: edge, y: 1), to: CGPoint(x: edge + radius, y: 1), radius: radius)
        shape.close()
        if !placement.pointerOnLeft {
            shape.transform(using: AffineTransform(m11: -1, m12: 0, m21: 0, m22: 1, tX: width, tY: 0))
        }
        NSColor(srgbRed: 24 / 255, green: 25 / 255, blue: 27 / 255, alpha: 0.91).setFill()
        shape.fill()
        NSColor(srgbRed: 244 / 255, green: 246 / 255, blue: 1, alpha: 0.12).setStroke()
        shape.lineWidth = 1
        shape.stroke()
    }
}
