import AppKit
import SwiftUI

/// The dot beside the cube. A view of its own rather than part of the image: a
/// template image has no colour, and the cube has to stay one to be inked for
/// a light and a dark menu bar.
final class StatusIconBadge: NSView {
    static let diameter: CGFloat = 6

    var badge: StatusIconState.Badge? {
        didSet {
            isHidden = badge == nil
            needsDisplay = true
        }
    }

    init() {
        super.init(frame: .zero)
        isHidden = true
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// Off the cube's top right corner, inside the button.
    static func frame(in button: CGRect) -> CGRect {
        let x = min(button.midX + StatusIcon.size.width / 2 - 1, button.maxX - diameter)
        return CGRect(x: x, y: button.midY + (4 - diameter / 2), width: diameter, height: diameter)
    }

    /// A click on the dot is a click on the icon.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        guard let badge else { return }
        // Resolved here, against the menu bar's own appearance.
        NSColor(badge == .permission ? Ink.warning : Ink.accent).setFill()
        NSBezierPath(ovalIn: bounds).fill()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }
}
