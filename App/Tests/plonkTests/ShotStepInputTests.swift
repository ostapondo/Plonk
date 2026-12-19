import AppKit
import Carbon.HIToolbox
import Testing
@testable import plonk

@MainActor
struct ShotStepInputTests {
    @Test func stepToolResizesASelectedHandleBeforeItHitsTheBadgeUnderneath() throws {
        let image = CGRect(x: 0, y: 0, width: 400, height: 300)
        let viewport = AnnotationViewport(image: image, pixels: image)
        let state = ShotAnnotationState(defaults: .init())
        state.tool = .stepNumber
        let marks = ShotMarkup()
        marks.interaction.begin(.rectangle, at: CGPoint(x: 0.25, y: 0.25), color: 0, width: 0.01)
        marks.interaction.end(at: CGPoint(x: 0.5, y: 0.5))
        let shape = try #require(marks.interaction.selectedMark)
        let badge = marks.interaction.placeStep(at: CGPoint(x: 0.5, y: 0.5), color: .red,
                                                captureWidth: image.width, diameter: 23)

        let corner = CGPoint(x: 200, y: 150)
        try #require(marks.beginGesture(at: corner, clicks: 1, in: viewport, session: state,
                                        captureWidth: image.width))
        #expect(marks.interaction.dragTarget != nil)
        marks.endGesture(at: CGPoint(x: 300, y: 225), shift: false, clicks: 1)
        #expect(marks.history.annotation(id: shape.id)?.points.last == CGPoint(x: 0.75, y: 0.75))
        #expect(marks.history.annotation(id: badge.id) == badge)
    }

    @Test func stepToolCanPlaceABadgeInsideARegionHighlight() {
        let image = CGRect(x: 0, y: 0, width: 400, height: 300)
        let viewport = AnnotationViewport(image: image, pixels: image)
        let state = ShotAnnotationState(defaults: .init())
        state.tool = .stepNumber
        let marks = ShotMarkup()
        marks.interaction.begin(.regionHighlight, at: CGPoint(x: 0.1, y: 0.1), color: 0, width: 0)
        marks.interaction.end(at: CGPoint(x: 0.9, y: 0.9))

        let point = CGPoint(x: image.midX, y: image.midY)
        #expect(marks.beginGesture(at: point, clicks: 1, in: viewport, session: state, captureWidth: image.width))
        marks.endGesture(at: point, shift: false, clicks: 1)
        #expect(marks.history.annotations.map(\.kind) == [.regionHighlight, .stepNumber])
        #expect(marks.draft?.step?.number == 1)
    }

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

    @Test(arguments: [false, true], [Annotation.Kind.rectangle, .arrow, .stepNumber, .mosaic])
    func escapeOnlyCancelsTheCurrentGesture(editor: Bool, tool: Annotation.Kind) throws {
        let state = ShotAnnotationState(defaults: .init())
        let (window, canvas, image, marks) = try makeCanvas(editor: editor, state: state)
        window.makeFirstResponder(canvas)
        let quick = canvas as? QuickShotCanvas
        var closed = false
        quick?.onCancel = { closed = true }
        marks.interaction.begin(.rectangle, at: CGPoint(x: 0.25, y: 0.25), color: 0, width: 0.01)
        marks.interaction.end(at: CGPoint(x: 0.5, y: 0.5))
        let original = marks.history.annotations
        marks.interaction.placeStep(at: .zero, color: .red, captureWidth: image.width)
        marks.stepHistory(redo: false)
        state.tool = tool
        let corner = editor ? CGPoint(x: image.midX, y: image.midY) : CGPoint(x: 450, y: 300)
        let blank = CGPoint(x: image.maxX - 50, y: image.maxY - 40)
        let start = tool == .rectangle ? corner : blank
        let end = CGPoint(x: start.x - 35, y: start.y - 35)
        func mouse(_ type: NSEvent.EventType, _ point: CGPoint) throws -> NSEvent {
            try #require(NSEvent.mouseEvent(with: type, location: canvas.convert(point, to: nil), modifierFlags: [],
                                             timestamp: 0, windowNumber: window.windowNumber, context: nil,
                                             eventNumber: 0, clickCount: 1, pressure: 1))
        }
        let escape = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                                                  windowNumber: window.windowNumber, context: nil, characters: "\u{1b}",
                                                  charactersIgnoringModifiers: "\u{1b}", isARepeat: false, keyCode: 53))
        canvas.mouseDown(with: try mouse(.leftMouseDown, start))
        canvas.mouseDragged(with: try mouse(.leftMouseDragged, end))
        if tool == .rectangle { #expect(marks.interaction.live?.id == original.first?.id) }
        if let quick { #expect(quick.isTrackingPointer) }
        canvas.keyDown(with: escape)
        #expect(!closed)
        #expect(marks.interaction.live == nil)
        canvas.mouseUp(with: try mouse(.leftMouseUp, end))
        #expect(marks.history.annotations == original)
        #expect(marks.canRedo)
        #expect(marks.draft == nil)
        if let quick {
            #expect(!quick.isTrackingPointer)
            quick.keyDown(with: escape)
            #expect(closed)
        }
    }

    private func makeCanvas(editor: Bool, state: ShotAnnotationState)
        throws -> (window: NSWindow, canvas: NSView, image: CGRect, marks: ShotMarkup) {
        let area = CGRect(x: 0, y: 0, width: 900, height: 600)
        let region = CGRect(x: 250, y: 150, width: 400, height: 250)
        if editor {
            let marks = ShotMarkup()
            let canvas = ShotEditorDragInput.InputView(.init(
                viewport: AnnotationViewport(image: region, pixels: CGRect(origin: .zero, size: region.size)), marks: marks, annotation: state,
                captureWidth: region.width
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
