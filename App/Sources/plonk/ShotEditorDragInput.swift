import SwiftUI

struct ShotEditorDragInput: NSViewRepresentable {
    let imageFrame: CGRect
    let minimumDragDistance: CGFloat
    var marks: ShotMarkup?
    var annotation: ShotAnnotationState?
    var captureWidth: CGFloat = 0
    var pixelViewport: CGRect?
    let onBegin: (CGPoint) -> Bool
    let onDrag: (_ point: CGPoint, _ shift: Bool) -> Void
    let onEnd: (_ point: CGPoint, _ shift: Bool) -> Void
    let onShiftChange: (Bool) -> Void
    let onCancel: () -> Void
    var onCopy: (() -> Void)?

    func makeNSView(context: Context) -> InputView { InputView(self) }

    func updateNSView(_ view: InputView, context: Context) {
        view.input = self
        view.updateTextViewport()
    }

    final class InputView: NSView {
        var input: ShotEditorDragInput
        private var gesture: (start: CGPoint, minimumDistance: CGFloat, moved: Bool)?
        private var dragging = false
        private var pointerArea: NSTrackingArea?
        private var viewport: CGRect { input.pixelViewport ?? CGRect(origin: .zero, size: input.imageFrame.size) }

        init(_ input: ShotEditorDragInput) {
            self.input = input
            super.init(frame: .zero)
            if let textInput = input.marks?.input {
                textInput.canvas = self
                addSubview(textInput)
            }
        }

        required init?(coder: NSCoder) { nil }
        override var isFlipped: Bool { true }
        override var acceptsFirstResponder: Bool { true }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            window?.acceptsMouseMovedEvents = true
            if let marks = input.marks, marks.draft != nil {
                marks.input.focus(asInitialResponder: true)
            }
        }

        func updateTextViewport() {
            input.marks?.input.setViewport(image: input.imageFrame, clip: input.imageFrame)
        }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            if let pointerArea { removeTrackingArea(pointerArea) }
            let area = NSTrackingArea(rect: .zero, options: [.activeInKeyWindow, .inVisibleRect, .mouseMoved, .cursorUpdate],
                                      owner: self, userInfo: nil)
            addTrackingArea(area)
            pointerArea = area
        }

        override func cursorUpdate(with event: NSEvent) { mouseMoved(with: event) }

        override func mouseMoved(with event: NSEvent) {
            guard gesture == nil else { return }
            let image = input.imageFrame
            let point = convert(event.locationInWindow, from: nil)
            let toolCursor: NSCursor = input.annotation?.tool == .text && image.contains(point) ? .iBeam : .arrow
            let cursor = input.marks?.editCursor(at: point, image: image, clip: image, viewport: viewport,
                                                tool: input.annotation?.tool) ?? toolCursor
            cursor.set()
        }

        override func mouseDown(with event: NSEvent) {
            // A second press can arrive mid-drag (a trackpad tap with another finger); it must not start a mark.
            guard gesture == nil else { return }
            input.marks?.finishText()
            window?.makeFirstResponder(self)
            cancelMark()
            let point = convert(event.locationInWindow, from: nil)
            let image = input.imageFrame
            if input.marks?.beginAnnotationEdit(at: point, image: image, clip: image, viewport: viewport,
                                                tool: input.annotation?.tool) == true {
                gesture = (point, 0, false)
                return
            }
            if input.annotation?.tool == .text || event.clickCount >= 2,
               handleTextClick(at: point, count: event.clickCount) { return }
            input.marks?.deselectText()
            guard input.imageFrame.contains(point), input.onBegin(point) else { return }
            gesture = (point, input.minimumDragDistance, false)
        }

        override func mouseDragged(with event: NSEvent) {
            guard var gesture else { return }
            let point = convert(event.locationInWindow, from: nil)
            let distance = hypot(point.x - gesture.start.x, point.y - gesture.start.y)
            if !gesture.moved, distance >= 1 {
                gesture.moved = true
                self.gesture = gesture
            }
            guard dragging || distance >= gesture.minimumDistance else { return }
            dragging = true
            input.onDrag(point, event.modifierFlags.contains(.shift))
        }

        override func mouseUp(with event: NSEvent) {
            guard let gesture else { return }
            let release = convert(event.locationInWindow, from: nil)
            // A click lands a fraction of a point from where it pressed on a trackpad; that is not a mark.
            let point = hypot(release.x - gesture.start.x, release.y - gesture.start.y) >= 1 ? release : gesture.start
            let isClick = !gesture.moved && point == gesture.start
            self.gesture = nil
            dragging = false
            if isClick, input.marks?.history.acceptsTextClick(event.clickCount) == true,
               handleTextClick(at: point, count: event.clickCount) {
                input.onCancel()
                return
            }
            input.onEnd(point, event.modifierFlags.contains(.shift))
            mouseMoved(with: event)
        }

        private func handleTextClick(at point: CGPoint, count: Int) -> Bool {
            guard let marks = input.marks, let annotation = input.annotation else { return false }
            return marks.clickText(at: point, count: count, image: input.imageFrame, clip: input.imageFrame,
                                   captureWidth: input.captureWidth, session: annotation)
        }

        override func flagsChanged(with event: NSEvent) {
            if dragging { input.onShiftChange(event.modifierFlags.contains(.shift)) }
            super.flagsChanged(with: event)
        }

        override func resignFirstResponder() -> Bool {
            cancelMark()
            return super.resignFirstResponder()
        }

        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            if window?.firstResponder === self, let marks = input.marks {
                switch ShotKeyCommand(keyCode: Int(event.keyCode), characters: event.charactersIgnoringModifiers,
                                      flags: event.modifierFlags, repeating: event.isARepeat) {
                case .undo:
                    marks.stepHistory(redo: false)
                    return true
                case .redo:
                    marks.stepHistory(redo: true)
                    return true
                case .copy where input.annotation?.tool == .text && marks.draft == nil:
                    input.onCopy?()
                    return input.onCopy != nil
                default: break
                }
            }
            return super.performKeyEquivalent(with: event)
        }

        override func keyDown(with event: NSEvent) {
            if input.marks?.deleteSelection(with: event) == true { return }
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
