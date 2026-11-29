import SwiftUI

struct ShotEditorDragInput: NSViewRepresentable {
    let minimumDistance: CGFloat
    let onBegin: (CGPoint) -> Bool
    let onDrag: (_ point: CGPoint, _ shift: Bool) -> Void
    let onEnd: (_ point: CGPoint, _ shift: Bool) -> Void
    let onShiftChange: (Bool) -> Void
    let onCancel: () -> Void

    func makeNSView(context: Context) -> InputView { InputView(self) }

    func updateNSView(_ view: InputView, context: Context) { view.input = self }

    final class InputView: NSView {
        var input: ShotEditorDragInput
        private var start: CGPoint?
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
            window?.makeFirstResponder(self)
            cancelMark()
            let point = convert(event.locationInWindow, from: nil)
            if input.onBegin(point) { start = point }
        }

        override func mouseDragged(with event: NSEvent) {
            guard let start else { return }
            let point = convert(event.locationInWindow, from: nil)
            guard dragging || hypot(point.x - start.x, point.y - start.y) >= input.minimumDistance else { return }
            dragging = true
            input.onDrag(point, event.modifierFlags.contains(.shift))
        }

        override func mouseUp(with event: NSEvent) {
            guard start != nil else { return }
            guard dragging || input.minimumDistance == 0 else {
                cancelMark()
                return
            }
            self.start = nil
            dragging = false
            input.onEnd(convert(event.locationInWindow, from: nil), event.modifierFlags.contains(.shift))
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
            if start != nil, event.charactersIgnoringModifiers == "\u{1b}" {
                cancelMark()
            } else {
                super.keyDown(with: event)
            }
        }

        private func cancelMark() {
            guard start != nil else { return }
            start = nil
            dragging = false
            input.onCancel()
        }
    }
}
