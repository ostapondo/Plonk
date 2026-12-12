import AppKit

final class ShotStepNoteBubble: NSView {
    static let preferredWidth: CGFloat = 216
    static let padding = CGSize(width: 8, height: 5)
    private static let pointer: CGFloat = 6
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

        var frame: CGRect {
            CGRect(x: body.minX - (pointerOnLeft ? ShotStepNoteBubble.pointer : 0), y: body.minY,
                   width: body.width + ShotStepNoteBubble.pointer, height: body.height)
        }
    }

    static func placement(badge: CGRect, clip: CGRect, height: CGFloat) -> Placement {
        let right = max(0, clip.maxX - badge.maxX - gap)
        let left = max(0, badge.minX - gap - clip.minX)
        let onRight = right >= preferredWidth || (left < preferredWidth && right >= left)
        let available = onRight ? right : left
        let maximum = max(0, clip.width - pointer)
        let width = min(preferredWidth, maximum, max(min(72, maximum), available))
        let x = onRight
            ? (badge.maxX + gap).clamped(to: (clip.maxX - maximum)...(clip.maxX - width))
            : (badge.minX - gap - width).clamped(to: clip.minX...(clip.minX + maximum - width))
        let lastTop = max(clip.minY, clip.maxY - minimumHeight)
        let y = (badge.midY - minimumHeight / 2).clamped(to: clip.minY...lastTop)
        let height = min(clip.maxY - y, max(minimumHeight, height))
        let center = (badge.midY - y).clamped(to: min(7, height / 2)...max(height / 2, height - 7))
        return Placement(body: CGRect(x: x, y: y, width: width, height: height),
                         pointerOnLeft: onRight, pointerCenter: center)
    }

    func place(_ position: Placement, clip: CGRect, documentHeight: CGFloat) {
        placement = position
        frame = position.frame.offsetBy(dx: -clip.minX, dy: -clip.minY)
        let origin = position.pointerOnLeft ? Self.pointer : 0
        let scrollFrame = CGRect(x: origin + Self.padding.width, y: Self.padding.height,
                                 width: max(1, position.body.width - 2 * Self.padding.width),
                                 height: max(1, position.body.height - 2 * Self.padding.height))
        if scroll.frame != scrollFrame { scroll.frame = scrollFrame }
        let height = max(scrollFrame.height, documentHeight)
        let size = CGSize(width: scrollFrame.width, height: height)
        if let editor = scroll.documentView, editor.frame.size != size { editor.setFrameSize(size) }
        scroll.hasVerticalScroller = documentHeight > scrollFrame.height
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let placement else { return }
        let x = placement.pointerOnLeft ? Self.pointer : 0
        let body = CGRect(x: x, y: 0, width: placement.body.width, height: bounds.height)
        let shape = NSBezierPath(roundedRect: body, xRadius: 5, yRadius: 5)
        let edge = placement.pointerOnLeft ? body.minX : body.maxX
        let tip = placement.pointerOnLeft ? bounds.minX : bounds.maxX
        let y = placement.pointerCenter
        let tipHeight = min(4, bounds.height / 2)
        let top = CGPoint(x: edge, y: y - tipHeight)
        let bottom = CGPoint(x: edge, y: y + tipHeight)
        shape.move(to: placement.pointerOnLeft ? top : bottom)
        shape.line(to: CGPoint(x: tip, y: y))
        shape.line(to: placement.pointerOnLeft ? bottom : top)
        shape.close()
        NSColor(srgbRed: 28 / 255, green: 29 / 255, blue: 31 / 255, alpha: 0.93).setFill()
        shape.fill()
    }
}
