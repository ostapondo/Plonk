import SwiftUI

struct ShotEditorDragInput: NSViewRepresentable {
    let imageFrame: CGRect
    let minimumDragDistance: CGFloat
    let onBegin: (CGPoint) -> Bool
    let onDrag: (_ point: CGPoint, _ shift: Bool) -> Void
    let onEnd: (_ point: CGPoint, _ shift: Bool) -> Void
    let onShiftChange: (Bool) -> Void
    let onCancel: () -> Void

    func makeNSView(context: Context) -> InputView { InputView(self) }

    func updateNSView(_ view: InputView, context: Context) { view.input = self }

    final class InputView: NSView {
        var input: ShotEditorDragInput
        private var gesture: (start: CGPoint, minimumDistance: CGFloat)?
        private var dragging = false

        init(_ input: ShotEditorDragInput) {
            self.input = input
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { nil }
        override var isFlipped: Bool { true }
        override var acceptsFirstResponder: Bool { true }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func mouseDown(with event: NSEvent) {
            // A second press can arrive mid-drag (a trackpad tap with another finger); it must not start a mark.
            guard gesture == nil else { return }
            window?.makeFirstResponder(self)
            cancelMark()
            let point = convert(event.locationInWindow, from: nil)
            guard input.imageFrame.contains(point), input.onBegin(point) else { return }
            gesture = (point, input.minimumDragDistance)
        }

        override func mouseDragged(with event: NSEvent) {
            guard let gesture else { return }
            let point = convert(event.locationInWindow, from: nil)
            let distance = hypot(point.x - gesture.start.x, point.y - gesture.start.y)
            guard dragging || distance >= gesture.minimumDistance else { return }
            dragging = true
            input.onDrag(point, event.modifierFlags.contains(.shift))
        }

        override func mouseUp(with event: NSEvent) {
            guard let gesture else { return }
            let release = convert(event.locationInWindow, from: nil)
            // A click lands a fraction of a point from where it pressed on a trackpad; that is not a mark.
            let point = hypot(release.x - gesture.start.x, release.y - gesture.start.y) >= 1 ? release : gesture.start
            self.gesture = nil
            dragging = false
            input.onEnd(point, event.modifierFlags.contains(.shift))
        }

        override func flagsChanged(with event: NSEvent) {
            if dragging { input.onShiftChange(event.modifierFlags.contains(.shift)) }
            super.flagsChanged(with: event)
        }

        override func resignFirstResponder() -> Bool {
            cancelMark()
            return super.resignFirstResponder()
        }

        override func keyDown(with event: NSEvent) {
            if gesture != nil, event.charactersIgnoringModifiers == "\u{1b}" {
                cancelMark()
            } else {
                super.keyDown(with: event)
            }
        }

        private func cancelMark() {
            guard gesture != nil else { return }
            gesture = nil
            dragging = false
            input.onCancel()
        }
    }
}
