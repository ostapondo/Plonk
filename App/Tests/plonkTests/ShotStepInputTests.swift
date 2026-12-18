import AppKit
import Carbon.HIToolbox
import Testing
@testable import plonk

@MainActor
struct ShotStepInputTests {
    @Test(arguments: [false, true])
    func canvasAndNoteHandleTheirOwnKeys(editor: Bool) throws {
        _ = NSApplication.shared
        let state = ShotAnnotationState(defaults: .init())
        let fixture = try makeCanvas(editor: editor, state: state)
        let window = fixture.window
        let canvas = fixture.canvas
        let image = fixture.image
        let marks = fixture.marks
        let center = CGPoint(x: image.midX, y: image.midY)
        window.makeFirstResponder(canvas)

        func key(_ code: Int, _ text: String) throws -> NSEvent {
            try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                                         windowNumber: window.windowNumber, context: nil, characters: text,
                                         charactersIgnoringModifiers: text, isARepeat: false, keyCode: UInt16(code)))
        }

        func click(at point: CGPoint, count: Int = 1) throws {
            for type: NSEvent.EventType in [.leftMouseDown, .leftMouseUp] {
                let event = try #require(NSEvent.mouseEvent(with: type, location: canvas.convert(point, to: nil),
                                                            modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
                                                            context: nil, eventNumber: 0, clickCount: count, pressure: 1))
                if type == .leftMouseDown { canvas.mouseDown(with: event) }
                else { canvas.mouseUp(with: event) }
            }
        }

        canvas.keyDown(with: try key(kVK_ANSI_8, "8"))
        #expect(state.tool == nil)
        marks.selectTool(.stepNumber, in: state)
        try click(at: center)
        #expect(marks.history.nextStepNumber == 2)
        let text = try #require(window.firstResponder as? NSTextView)
        #expect(text.string.isEmpty)
        text.keyDown(with: try key(kVK_ANSI_8, "8"))
        text.keyDown(with: try key(kVK_Return, "\r"))
        text.keyDown(with: try key(kVK_ANSI_8, "8"))
        text.keyDown(with: try key(kVK_Delete, "\u{7f}"))
        #expect(text.string == "8\n")
        #expect(marks.history.nextStepNumber == 2)
        text.keyDown(with: try key(kVK_Escape, "\u{1b}"))
        #expect(window.firstResponder === canvas)
        #expect(marks.history.annotations.first?.step?.note == "8\n")
        canvas.keyDown(with: try key(kVK_ForwardDelete, "\u{7f}"))
        #expect(marks.history.annotations.isEmpty)
        #expect(marks.history.nextStepNumber == 1)
        marks.stepHistory(redo: false)
        #expect(marks.history.annotations.first?.step?.note == "8\n")

        try click(at: center, count: 2)
        let reopened = try #require(window.firstResponder as? NSTextView)
        #expect(reopened.string == "8\n")
        reopened.insertText(" continued", replacementRange: NSRange(location: 1, length: 0))
        try click(at: CGPoint(x: center.x - 72, y: center.y))
        let next = try #require(window.firstResponder as? NSTextView)
        #expect(next !== reopened)
        #expect(next.string.isEmpty)
        #expect(marks.history.annotations.compactMap { $0.step?.number } == [1, 2])
        #expect(marks.history.annotations.first?.step?.note == "8 continued\n")
        next.keyDown(with: try key(kVK_Escape, "\u{1b}"))
        #expect(window.firstResponder === canvas)
        #expect(marks.history.annotations.last?.step?.number == 2)
    }

    private func makeCanvas(editor: Bool, state: ShotAnnotationState)
        throws -> (window: NSWindow, canvas: NSView, image: CGRect, marks: ShotMarkup) {
        let area = CGRect(x: 0, y: 0, width: 900, height: 600)
        let region = CGRect(x: 250, y: 150, width: 400, height: 250)
        if editor {
            let marks = ShotMarkup()
            let canvas = ShotEditorDragInput.InputView(.init(
                imageFrame: region, minimumDragDistance: 1, marks: marks, annotation: state,
                captureWidth: region.width, onBegin: { _ in false }, onDrag: { _, _ in }, onEnd: { _, _ in },
                onShiftChange: { _ in }, onCancel: {}
            ))
            let window = NSWindow(contentRect: area, styleMask: .borderless, backing: .buffered, defer: false)
            window.contentView = canvas
            canvas.updateTextViewport()
            return (window, canvas, region, marks)
        }
        let context = try #require(CGContext(data: nil, width: 900, height: 600, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let bitmap = ShotBitmap(image: try #require(context.makeImage()), displaySize: area.size)
        let window = QuickShotWindow(frame: area, visibleFrame: area, bitmap: bitmap, fixed: false,
                                     model: AppModel(), annotation: state)
        window.canvas.select(region)
        return (window, window.canvas, region, window.canvas.marks)
    }
}
