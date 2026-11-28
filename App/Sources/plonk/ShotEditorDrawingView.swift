import SwiftUI

struct ShotEditorDrawingView: NSViewRepresentable {
    let onBegin: (CGPoint) -> Bool
    let onDrag: (CGPoint) -> Void
    let onEnd: (CGPoint) -> Void
    let onCancel: () -> Void

    func makeNSView(context: Context) -> DrawingView { DrawingView(drawing: self) }

    func updateNSView(_ view: DrawingView, context: Context) {
        view.drawing = self
    }

    final class DrawingView: NSView {
        var drawing: ShotEditorDrawingView
        private var drawingMark = false

        init(drawing: ShotEditorDrawingView) {
            self.drawing = drawing
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { nil }
        override var isFlipped: Bool { true }
        override var acceptsFirstResponder: Bool { true }

        override func mouseDown(with event: NSEvent) {
            window?.makeFirstResponder(self)
            cancelMark()
            drawingMark = drawing.onBegin(convert(event.locationInWindow, from: nil))
        }

        override func mouseDragged(with event: NSEvent) {
            if drawingMark { drawing.onDrag(convert(event.locationInWindow, from: nil)) }
        }

        override func mouseUp(with event: NSEvent) {
            guard drawingMark else { return }
            drawingMark = false
            drawing.onEnd(convert(event.locationInWindow, from: nil))
        }

        override func resignFirstResponder() -> Bool {
            cancelMark()
            return super.resignFirstResponder()
        }

        override func keyDown(with event: NSEvent) {
            if drawingMark, event.charactersIgnoringModifiers == "\u{1b}" {
                cancelMark()
            } else {
                super.keyDown(with: event)
            }
        }

        private func cancelMark() {
            guard drawingMark else { return }
            drawingMark = false
            drawing.onCancel()
        }
    }
}
