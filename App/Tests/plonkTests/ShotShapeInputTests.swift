import AppKit
import SwiftUI
import Testing
@testable import plonk

@MainActor
struct ShotShapeInputTests {
    @Test func quickActionsMovesOneMarkWithoutChangingTheDrawingTool() throws {
        _ = NSApplication.shared
        let frame = CGRect(x: 0, y: 0, width: 900, height: 650)
        let context = try #require(CGContext(data: nil, width: 900, height: 650, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let bitmap = ShotBitmap(image: try #require(context.makeImage()), displaySize: frame.size)
        let state = ShotAnnotationState(defaults: .init())
        let window = QuickShotWindow(frame: frame, visibleFrame: frame, bitmap: bitmap, fixed: false,
                                     model: AppModel(), annotation: state)
        let canvas = window.canvas
        canvas.select(CGRect(x: 100, y: 100, width: 700, height: 400))
        func drag(_ start: CGPoint, _ end: CGPoint, release: CGPoint? = nil) throws {
            func mouse(_ type: NSEvent.EventType, _ point: CGPoint) throws -> NSEvent {
                try #require(NSEvent.mouseEvent(with: type, location: canvas.convert(point, to: nil), modifierFlags: [],
                                                 timestamp: 0, windowNumber: window.windowNumber, context: nil,
                                                 eventNumber: 0, clickCount: 1, pressure: 1))
            }
            canvas.mouseDown(with: try mouse(.leftMouseDown, start))
            canvas.mouseDragged(with: try mouse(.leftMouseDragged, end))
            canvas.mouseUp(with: try mouse(.leftMouseUp, release ?? end))
        }
        state.tool = .rectangle
        try drag(CGPoint(x: 200, y: 200), CGPoint(x: 400, y: 300))
        let original = canvas.marks.history.annotations
        let rectangle = try #require(original.first)
        #expect(canvas.markup.rootView.selection?.id == rectangle.id)
        let corner = CGPoint(x: 400, y: 200)
        let hover = canvas.marks.editCursor(at: corner, in: canvas.annotationViewport)
        #expect(hover != nil && hover != NSCursor.openHand)
        try drag(corner, CGPoint(x: 420, y: 180))
        let resized = try #require(canvas.marks.interaction.selectedMark)
        let resizedRect = resized.boundingRect(in: frame.size)
        #expect(abs(resizedRect.maxX - 420) < 0.001 && abs(resizedRect.minY - 180) < 0.001)
        #expect(abs(resizedRect.minX - 200) < 0.001 && abs(resizedRect.maxY - 300) < 0.001)
        canvas.handle(.undo)
        #expect(canvas.marks.history.annotations == original)

        try drag(corner, CGPoint(x: 450, y: 180), release: CGPoint(x: 400.5, y: 200))
        #expect(canvas.marks.history.annotations == original)
        #expect(canvas.marks.canRedo)

        state.tool = .arrow
        let edge = CGPoint(x: 250, y: 197)
        #expect(canvas.marks.editCursor(at: edge, in: canvas.annotationViewport, tool: state.tool) == NSCursor.openHand)
        try drag(edge, CGPoint(x: 300, y: 247))
        let moved = canvas.marks.history.annotations
        #expect(moved.map(\.id) == original.map(\.id))
        let rect = try #require(moved.first?.boundingRect(in: frame.size))
        #expect(abs(rect.minX - 250) < 0.001 && abs(rect.minY - 250) < 0.001)
        #expect(abs(rect.width - 200) < 0.001 && abs(rect.height - 100) < 0.001)
        #expect(canvas.markup.rootView.selection?.id == moved.first?.id)
        #expect(state.tool == .arrow)
        canvas.handle(.undo)
        #expect(canvas.marks.history.annotations == original)
        canvas.handle(.redo)
        #expect(canvas.marks.history.annotations == moved)

        let kind = try #require(state.styleKind(for: canvas.marks.interaction))
        #expect(kind == .rectangle)
        let style = try #require(canvas.marks.strokeStyle(kind, in: state, viewWidth: frame.width))
        style.wrappedValue.color = .blue
        let recolored = try #require(canvas.marks.interaction.selectedMark)
        #expect(recolored.colorIndex == AnnotationColor.blue.index)
        #expect(recolored.width == rectangle.width)
        #expect(canvas.markup.rootView.selection?.color == AnnotationColor.blue.paint)
        #expect(state.styles.arrow == .init())

        let dial = QuickShotStyleControls(kind: kind, annotation: state, marks: canvas.marks,
                                         viewWidth: frame.width, sizeHovered: .constant(false)).sizeDial
        dial.onEditingChanged(true)
        dial.value = 7
        #expect(canvas.marks.interaction.selectedMark?.width == 7 / Double(frame.width))
        #expect(canvas.marks.history.annotations == [recolored])
        dial.value = 11
        dial.onEditingChanged(false)
        #expect(canvas.marks.interaction.selectedMark?.width == 11 / Double(frame.width))
        canvas.handle(.undo)
        #expect(canvas.marks.history.annotations == [recolored])
        dial.onEditingChanged(true)
        dial.value = 6
        dial.value = 4
        dial.onEditingChanged(false)
        #expect(canvas.marks.history.annotations == [recolored])
        #expect(canvas.marks.canRedo)
        canvas.handle(.redo)
        #expect(canvas.marks.interaction.selectedMark?.width == 11 / Double(frame.width))

        let beforeDrawing = canvas.marks.history.annotations
        let blank = CGPoint(x: 350, y: 300)
        #expect(canvas.marks.editCursor(at: blank, in: canvas.annotationViewport) == nil)
        try drag(blank, CGPoint(x: 500, y: 400))
        #expect(canvas.marks.history.annotations.map(\.kind) == [.rectangle, .arrow])
        #expect(canvas.marks.history.annotations.first == beforeDrawing.first)
    }

    @Test func aDragStartingInToleranceKeepsItsTargetAcrossAnotherStroke() throws {
        let image = CGRect(x: 20, y: 40, width: 256, height: 128)
        let viewport = AnnotationViewport(image: image, pixels: CGRect(x: 0, y: 0, width: 512, height: 256))
        let session = ShotAnnotationState(defaults: .init())
        session.tool = .arrow
        let back = Annotation(kind: .line, points: [CGPoint(x: 0.25, y: 0.25), CGPoint(x: 0.75, y: 0.25)],
                              colorIndex: 0, width: 1.0 / 256)
        let front = Annotation(kind: .line, points: [CGPoint(x: 0.25, y: 0.75), CGPoint(x: 0.75, y: 0.75)],
                               colorIndex: 0, width: 1.0 / 256)
        var history = AnnotationHistory()
        history.append(back)
        history.append(front)
        let marks = ShotMarkup(history: history)
        let start = CGPoint(x: 148, y: 76)
        let outside = CGPoint(x: 148, y: 76.125)
        let end = CGPoint(x: 212, y: 136)
        #expect(marks.editCursor(at: outside, in: viewport, tool: session.tool) == nil)
        #expect(marks.editCursor(at: start, in: viewport, tool: session.tool) == NSCursor.openHand)

        let click = try #require(marks.beginGesture(at: start, clicks: 1, in: viewport, session: session,
                                                    captureWidth: image.width))
        click.end(at: start, shift: false, clicks: 1)
        #expect(marks.selectedMark == back.id)
        #expect(marks.history.annotations == [back, front])
        #expect(marks.draft == nil)

        var drag = try #require(marks.beginGesture(at: start, clicks: 1, in: viewport, session: session,
                                                   captureWidth: image.width))
        drag.drag(to: end, shift: false)
        #expect(marks.interaction.live?.id == back.id)
        drag.end(at: end, shift: false, clicks: 1)
        #expect(marks.history.annotations.first?.points == [CGPoint(x: 0.5, y: 0.71875), CGPoint(x: 1, y: 0.71875)])
        #expect(marks.history.annotations.last == front)
        #expect(marks.selectedMark == back.id)
        #expect(session.tool == .arrow)
        marks.stepHistory(redo: false)
        #expect(marks.history.annotations == [back, front])
    }

    @Test func editorUsesTheFittedOriginAndReplaysShiftWithoutPointerMovement() throws {
        _ = NSApplication.shared
        let frame = CGRect(x: 0, y: 0, width: 400, height: 300)
        let image = CGRect(x: 0, y: 50, width: 400, height: 200)
        let viewport = CGRect(x: 23, y: 40, width: 800, height: 400)
        let marks = ShotMarkup()
        marks.interaction.begin(.ellipse, at: CGPoint(x: 0.25, y: 0.25), color: 0, width: 0.01)
        marks.interaction.end(at: CGPoint(x: 0.75, y: 0.75))
        let original = marks.history.annotations
        let input = ShotEditorDragInput.InputView(.init(
            viewport: AnnotationViewport(image: image, pixels: viewport), marks: marks,
            annotation: ShotAnnotationState(defaults: .init()), captureWidth: image.width
        ))
        let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = input
        func mouse(_ type: NSEvent.EventType, _ x: CGFloat, _ y: CGFloat, shift: Bool = false) throws -> NSEvent {
            try #require(NSEvent.mouseEvent(with: type, location: input.convert(CGPoint(x: x, y: y), to: nil),
                                             modifierFlags: shift ? .shift : [], timestamp: 0,
                                             windowNumber: window.windowNumber, context: nil,
                                             eventNumber: 0, clickCount: 1, pressure: 1))
        }
        let corner = CGPoint(x: 300, y: 200)
        #expect(marks.editCursor(at: corner, in: input.input.viewport) != nil)
        #expect(marks.editCursor(at: CGPoint(x: 350, y: 210), in: input.input.viewport) == nil)
        input.mouseDown(with: try mouse(.leftMouseDown, 300, 200))
        input.mouseDragged(with: try mouse(.leftMouseDragged, 350, 200))
        #expect(marks.interaction.live?.points.last == CGPoint(x: 0.875, y: 0.75))
        input.flagsChanged(with: try #require(NSEvent.keyEvent(
            with: .flagsChanged, location: .zero, modifierFlags: .shift, timestamp: 0,
            windowNumber: window.windowNumber, context: nil, characters: "", charactersIgnoringModifiers: "",
            isARepeat: false, keyCode: 56
        )))
        let preview = try #require(marks.interaction.live)
        #expect(preview.points.last == CGPoint(x: 0.875, y: 0.875))
        #expect(marks.history.annotations == original)
        input.mouseUp(with: try mouse(.leftMouseUp, 350, 200, shift: true))
        #expect(marks.history.annotations == [preview])
        marks.stepHistory(redo: false)
        #expect(marks.history.annotations == original)
        input.mouseDown(with: try mouse(.leftMouseDown, 300, 200))
        input.mouseDragged(with: try mouse(.leftMouseDragged, 350, 200))
        input.mouseUp(with: try mouse(.leftMouseUp, 300.5, 200))
        #expect(marks.history.annotations == original)
        #expect(marks.canRedo)
        input.mouseDown(with: try mouse(.leftMouseDown, 300, 200))
        input.mouseUp(with: try mouse(.leftMouseUp, 301, 200))
        #expect(!marks.canRedo)
        let resized = try #require(marks.history.annotations.first)
        #expect(abs(resized.boundingRect(in: image.size).maxX - 301) < 0.001)
    }
}
