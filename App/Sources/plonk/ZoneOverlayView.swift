import AppKit

/// The overlay's content: the zones, and the one place a click or a hover on
/// them arrives.
final class ZoneOverlayView: NSView {
    weak var overlay: ZoneOverlay?
    private var tiles: [ZoneTileView] = []

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// The gap is drawn as well as applied, so the overlay is a preview of
    /// where the window will actually land — which means it is clamped the
    /// same way, or a wide gap on a narrow zone draws a rect that no window
    /// will ever be given. And nothing but the gap: a layout with gap 0 draws
    /// zones that touch, because that is where its windows go.
    func rebuild(zones: [ZoneRect], size: CGSize, appearance: ZoneAppearance) {
        tiles.forEach { $0.removeFromSuperview() }
        // A single zone is the edge-snap preview; there is nothing to tell apart.
        let numbered = appearance.showNumbers && zones.count > 1
        tiles = zones.enumerated().map { index, zone in
            let rect = NSRect(
                x: zone.x * size.width, y: size.height - (zone.y + zone.h) * size.height,
                width: zone.w * size.width, height: zone.h * size.height)
            return ZoneTileView(
                frame: ZoneGeometry.inset(rect, by: appearance.gap), zone: zone,
                number: numbered ? index + 1 : nil)
        }
        tiles.forEach(addSubview)
    }

    func paint(highlighted: Set<Int>, appearance: ZoneAppearance) {
        for (index, tile) in tiles.enumerated() {
            // Per zone, not per set: the hue is the number.
            tile.paint = ZonePaint(
                tint: appearance.tint(for: index), opacity: appearance.opacity,
                target: highlighted.contains(index))
        }
    }

    /// The smallest zone drawn under a point, so overlapping sets are
    /// clickable the way they are droppable.
    func zoneIndex(at point: NSPoint) -> Int? {
        tiles.enumerated().filter { $0.element.frame.contains(point) }
            .min {
                $0.element.frame.width * $0.element.frame.height < $1.element.frame.width * $1.element.frame.height
            }?
            .offset
    }

    /// The first click counts: the panel is never key, so without this the
    /// click that lands on a zone would only be asked to make it so.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        guard let overlay, overlay.interactive,
            let zone = zoneIndex(at: convert(event.locationInWindow, from: nil))
        else { return }
        overlay.onPick?(zone)
    }

    override func mouseMoved(with event: NSEvent) {
        guard let overlay, overlay.interactive else { return }
        overlay.onHover?(zoneIndex(at: convert(event.locationInWindow, from: nil)))
    }
}

/// One zone. The colour and the outline are the layer's, so moving the target
/// from zone to zone while a window is dragged redraws nothing.
private final class ZoneTileView: NSView {
    var paint: ZonePaint? {
        didSet {
            guard paint != oldValue, let paint else { return }
            layer?.backgroundColor = paint.fill.cgColor
            layer?.borderColor = paint.edge?.cgColor
            layer?.borderWidth = paint.edge == nil ? 0 : 1
            outline.borderColor = paint.outline?.cgColor
            outline.isHidden = paint.outline == nil
            labels.forEach { $0.textColor = paint.ink }
        }
    }
    private var labels: [NSTextField] = []
    /// Under the layer's own border, which Core Animation draws over sublayers.
    private let outline = CALayer()

    init(frame: NSRect, zone: ZoneRect, number: Int?) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = 10
        layer?.masksToBounds = true
        outline.frame = CGRect(origin: .zero, size: frame.size)
        outline.cornerRadius = 10
        outline.borderWidth = ZonePaint.outlineWidth + 1
        outline.isHidden = true
        outline.actions = ["hidden": NSNull(), "borderColor": NSNull()]
        layer?.addSublayer(outline)

        // A name is drawn whether or not the numbers are: it was asked for.
        let layout = ZoneLabels(zone: frame.size, named: zone.name != nil, numbered: number != nil)
        var free = frame.width - 2 * layout.inset
        if layout.showsFraction {
            let field = label(
                ZoneDrawing.fraction(zone),
                .monospacedSystemFont(ofSize: 13, weight: .regular), baseline: layout.nameBaseline)
            field.frame.origin.x = frame.width - layout.inset - field.frame.width
            free -= field.frame.width + layout.inset
        }
        if let name = zone.name {
            let field = label(
                name, .systemFont(ofSize: layout.nameSize, weight: .medium), baseline: layout.nameBaseline)
            field.lineBreakMode = .byTruncatingTail
            field.frame.size.width = min(field.frame.width, max(free, 0))
            field.frame.origin.x = layout.inset
        }
        if let number {
            let field = label(
                "\(number)", .systemFont(ofSize: layout.numberSize, weight: .medium), baseline: layout.numberBaseline)
            field.frame.origin.x = layout.inset
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// The views in between take no clicks; they are all the overlay's.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    private func label(_ text: String, _ font: NSFont, baseline: CGFloat) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = font
        field.sizeToFit()
        field.frame.origin.y = baseline - (field.frame.height - field.firstBaselineOffsetFromTop)
        addSubview(field)
        labels.append(field)
        return field
    }
}
