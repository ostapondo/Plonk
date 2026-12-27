import AppKit

// One borderless click-through window per screen that draws a zone set while a
// window is being dragged. Zones are numbered so a set with more than a couple
// of them can be told apart at a glance; the hovered one is emphasized. While
// ⌃⌥Z is held the same window takes clicks instead, and the zone clicked is
// where the front window goes; see DragSnapManager+Pick.

final class ZoneOverlay {
    private let window: NSPanel
    private let content = ZoneOverlayView(frame: .zero)
    /// Set while the zones are there to be clicked. A picture the rest of the
    /// time, so a drag over it reaches the window underneath.
    var interactive = false {
        didSet {
            window.ignoresMouseEvents = !interactive
            window.acceptsMouseMovedEvents = interactive
        }
    }
    /// The zone clicked, and the zone under the pointer or nil off all of them.
    var onPick: ((Int) -> Void)?
    var onHover: ((Int?) -> Void)?
    private var lastZones: [ZoneRect] = []
    private var lastVisible = NSRect.zero
    private var appearance = ZoneAppearance()

    init() {
        // A panel that never activates: a click on a zone must not bring
        // Plonk forward, or the window it is for would lose focus to it.
        window = NSPanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = .screenSaver
        window.ignoresMouseEvents = true
        window.hasShadow = false
        window.collectionBehavior = [.canJoinAllSpaces, .transient]
        content.overlay = self
        window.contentView = content
    }

    /// `highlighted` is a set rather than one index because a span covers
    /// several zones at once and all of them have to read as the drop target.
    func show(
        zones: [ZoneRect], highlighted: Set<Int>, visible: NSRect,
        appearance: ZoneAppearance = ZoneAppearance()
    ) {
        // Rebuilding subviews on every mouse move would drop frames, so the
        // geometry is only rebuilt when it actually changed.
        if zones != lastZones || visible != lastVisible || appearance != self.appearance {
            lastZones = zones
            lastVisible = visible
            self.appearance = appearance
            window.setFrame(visible, display: false)
            content.rebuild(zones: zones, size: visible.size, appearance: appearance)
        }
        content.paint(highlighted: highlighted, appearance: appearance)
        if !window.isVisible { window.orderFrontRegardless() }
    }

    func hide() {
        window.orderOut(nil)
    }
}
