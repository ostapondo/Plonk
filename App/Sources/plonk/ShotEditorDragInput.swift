import SwiftUI

struct ShotEditorDragInput: NSViewRepresentable {
    let viewport: AnnotationViewport
    let marks: ShotMarkup
    let annotation: ShotAnnotationState
    let captureWidth: CGFloat
    var onCopy: (() -> Void)?

    func makeNSView(context: Context) -> InputView { InputView(self) }

    func updateNSView(_ view: InputView, context: Context) {
        view.input = self
        view.updateTextViewport()
    }

    final class InputView: NSView {
        var input: ShotEditorDragInput
        private var gesture: AnnotationGesture?
        private var pointerArea: NSTrackingArea?

        init(_ input: ShotEditorDragInput) {
            self.input = input
            super.init(frame: .zero)
            input.marks.input.canvas = self
            addSubview(input.marks.input)
        }

        required init?(coder: NSCoder) { nil }
        override var isFlipped: Bool { true }
        override var acceptsFirstResponder: Bool { true }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            window?.acceptsMouseMovedEvents = true
            if input.marks.draft != nil {
                input.marks.input.focus(asInitialResponder: true)
            }
        }

        func updateTextViewport() {
            input.marks.updateViewport(image: input.viewport.imageFrame, clip: input.viewport.clip)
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
            guard gesture == nil, !input.marks.isTrackingStep else { return }
            let image = input.viewport.imageFrame
            let point = convert(event.locationInWindow, from: nil)
            let toolCursor: NSCursor = input.annotation.tool == .text && image.contains(point) ? .iBeam : .arrow
            let cursor = input.marks.editCursor(at: point, in: input.viewport, tool: input.annotation.tool) ?? toolCursor
            cursor.set()
        }

        override func mouseDown(with event: NSEvent) {
            guard gesture == nil, !input.marks.isTrackingStep else { return }
            input.marks.finishText()
            window?.makeFirstResponder(self)
            let point = convert(event.locationInWindow, from: nil)
            gesture = input.marks.beginGesture(at: point, clicks: event.clickCount, in: input.viewport,
                                               session: input.annotation, captureWidth: input.captureWidth)
        }

        override func mouseDragged(with event: NSEvent) {
            let point = convert(event.locationInWindow, from: nil)
            if input.marks.isTrackingStep {
                input.marks.dragStep(to: point, image: input.viewport.imageFrame, clip: input.viewport.clip)
                return
            }
            gesture?.drag(to: point, shift: event.modifierFlags.contains(.shift))
        }

        override func mouseUp(with event: NSEvent) {
            let point = convert(event.locationInWindow, from: nil)
            if input.marks.isTrackingStep {
                input.marks.endStep(at: point, image: input.viewport.imageFrame, clip: input.viewport.clip)
                return
            }
            guard let gesture else { return }
            self.gesture = nil
            gesture.end(at: point, shift: event.modifierFlags.contains(.shift), clicks: event.clickCount)
            mouseMoved(with: event)
        }

        override func flagsChanged(with event: NSEvent) {
            gesture?.updateShift(event.modifierFlags.contains(.shift))
            super.flagsChanged(with: event)
        }

        override func resignFirstResponder() -> Bool {
            cancelMark()
            return super.resignFirstResponder()
        }

        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            if window?.firstResponder === self {
                let marks = input.marks
                switch ShotKeyCommand(keyCode: Int(event.keyCode), characters: event.charactersIgnoringModifiers,
                                      flags: event.modifierFlags, repeating: event.isARepeat) {
                case .undo:
                    marks.stepHistory(redo: false)
                    return true
                case .redo:
                    marks.stepHistory(redo: true)
                    return true
                case .copy where marks.draft == nil && (input.annotation.tool == .text || input.annotation.tool == .stepNumber):
                    input.onCopy?()
                    return input.onCopy != nil
                default: break
                }
            }
            return super.performKeyEquivalent(with: event)
        }

        override func keyDown(with event: NSEvent) {
            if input.marks.deleteSelection(with: event) { return }
            if (gesture != nil || input.marks.isTrackingStep), event.charactersIgnoringModifiers == "\u{1b}" {
                cancelMark()
            } else {
                super.keyDown(with: event)
            }
        }

        private func cancelMark() {
            input.marks.cancelStep()
            gesture?.cancel()
            gesture = nil
        }
    }
}
