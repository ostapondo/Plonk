import AppKit
import Testing
@testable import plonk

@MainActor
struct ShotEditorDragInputTests {
    @Test func clickingExistingTextSelectsItAndDraggingStillDrawsWithTheActiveTool() throws {
        _ = NSApplication.shared
        let frame = CGRect(x: 0, y: 0, width: 400, height: 300)
        let annotation = ShotAnnotationState(defaults: .init())
        annotation.tool = .arrow
        let marks = ShotMarkup()
        let mark = Annotation.text(at: CGPoint(x: 0.25, y: 0.25), content: "Existing text",
                                   style: annotation.styles.text, captureWidth: frame.width)
        marks.interaction.commitText(mark)
        let view = ShotEditorDragInput.InputView(.init(
            viewport: AnnotationViewport(image: frame, pixels: CGRect(origin: .zero, size: frame.size)),
            marks: marks, annotation: annotation, captureWidth: frame.width
        ))
        let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = view
        view.updateTextViewport()

        func mouse(_ type: NSEvent.EventType, at point: CGPoint, clicks: Int = 1) throws -> NSEvent {
            try #require(NSEvent.mouseEvent(with: type, location: view.convert(point, to: nil), modifierFlags: [],
                                             timestamp: 0, windowNumber: window.windowNumber, context: nil,
                                             eventNumber: 0, clickCount: clicks, pressure: 1))
        }

        let start = CGPoint(x: 105, y: 85)
        let end = CGPoint(x: 170, y: 130)
        view.mouseDown(with: try mouse(.leftMouseDown, at: start))
        view.mouseDragged(with: try mouse(.leftMouseDragged, at: end))
        view.mouseUp(with: try mouse(.leftMouseUp, at: end))
        #expect(marks.history.annotations.map(\.kind) == [.text, .arrow])
        #expect(marks.editCursor(at: start, in: view.input.viewport) == NSCursor.openHand)

        view.mouseDown(with: try mouse(.leftMouseDown, at: start))
        view.mouseUp(with: try mouse(.leftMouseUp, at: start))
        #expect(marks.interaction.selectedID == marks.history.annotations.last?.id)
        #expect(annotation.tool == .arrow)

        let textPoint = CGPoint(x: 145, y: 85)
        view.mouseDown(with: try mouse(.leftMouseDown, at: textPoint))
        let clickRelease = CGPoint(x: textPoint.x + 0.5, y: textPoint.y)
        view.mouseDragged(with: try mouse(.leftMouseDragged, at: clickRelease))
        view.mouseUp(with: try mouse(.leftMouseUp, at: clickRelease))
        #expect(annotation.tool == .text)
        #expect(marks.selectedText == mark.id)
        #expect(marks.draft == nil)
        #expect(marks.history.annotations.map(\.kind) == [.text, .arrow])
        #expect(marks.interaction.live == nil)

        let destination = CGPoint(x: textPoint.x + 40, y: textPoint.y + 30)
        view.mouseDown(with: try mouse(.leftMouseDown, at: textPoint, clicks: 2))
        view.mouseDragged(with: try mouse(.leftMouseDragged, at: destination, clicks: 2))
        #expect(marks.interaction.live?.id == mark.id)
        view.mouseUp(with: try mouse(.leftMouseUp, at: destination, clicks: 2))
        let moved = try #require(marks.history.annotations.first)
        let position = try #require(moved.points.first)
        #expect(abs(position.x - 0.35) < 0.0001 && abs(position.y - 0.35) < 0.0001)
        #expect(moved.text == mark.text)
        #expect(marks.selectedText == mark.id)
        marks.stepHistory(redo: false)
        #expect(marks.history.annotations.first == mark)
        marks.stepHistory(redo: true)
        #expect(marks.history.annotations.first == moved)

        view.mouseDown(with: try mouse(.leftMouseDown, at: destination))
        view.mouseDragged(with: try mouse(.leftMouseDragged, at: textPoint))
        let delete = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                                                   windowNumber: window.windowNumber, context: nil, characters: "\u{7f}",
                                                   charactersIgnoringModifiers: "\u{7f}", isARepeat: false, keyCode: 51))
        view.keyDown(with: delete)
        #expect(marks.interaction.live == nil)
        #expect(marks.history.annotations.map(\.kind) == [.arrow])
        view.mouseUp(with: try mouse(.leftMouseUp, at: textPoint))
        marks.stepHistory(redo: false)
        #expect(marks.history.annotations.first == moved)
    }

    @Test(arguments: [Annotation.Kind.line, .arrow])
    func lineGestureStartsInsideTheImageAndKeepsTheMouseDownStyle(_ kind: Annotation.Kind) throws {
        _ = NSApplication.shared
        let annotation = ShotAnnotationState(defaults: .init())
        annotation.tool = kind
        let frame = CGRect(x: 0, y: 50, width: 400, height: 200)
        let marks = ShotMarkup()
        let input = ShotEditorDragInput.InputView(.init(
            viewport: AnnotationViewport(image: frame, pixels: CGRect(origin: .zero, size: frame.size)),
            marks: marks, annotation: annotation, captureWidth: frame.width
        ))
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 400, height: 300),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = input

        func mouse(_ type: NSEvent.EventType, at point: CGPoint) throws -> NSEvent {
            try #require(NSEvent.mouseEvent(with: type, location: input.convert(point, to: nil), modifierFlags: [],
                                             timestamp: 0, windowNumber: window.windowNumber, context: nil,
                                             eventNumber: 0, clickCount: 1, pressure: 1))
        }

        let start = CGPoint(x: 100, y: 100)
        input.mouseDown(with: try mouse(.leftMouseDown, at: CGPoint(x: 100, y: 20)))
        input.mouseDragged(with: try mouse(.leftMouseDragged, at: start))
        input.mouseUp(with: try mouse(.leftMouseUp, at: start))
        #expect(marks.interaction.annotations.isEmpty)

        input.mouseDown(with: try mouse(.leftMouseDown, at: start))
        let keyPath = try #require(AnnotationStyles.path(for: kind))
        annotation.styles[keyPath: keyPath] = .init(width: 8, color: .blue)
        let bend = CGPoint(x: 100.5, y: 100)
        input.mouseDragged(with: try mouse(.leftMouseDragged, at: bend))
        #expect(marks.interaction.live?.points.last == ImageFit.unitPoint(bend, in: frame))
        let end = CGPoint(x: 300, y: 260)
        input.mouseUp(with: try mouse(.leftMouseUp, at: end))
        let mark = try #require(marks.interaction.annotations.first)
        #expect(marks.interaction.selectedID == mark.id)
        #expect(mark.points == [ImageFit.unitPoint(start, in: frame), ImageFit.unitPoint(end, in: frame)])
        #expect(mark.colorIndex == AnnotationColor.red.index)
        #expect(mark.width * frame.width == 4)
        #expect(marks.interaction.live == nil)
    }

    @Test(arguments: [Annotation.Kind.line, .arrow])
    func aClickThatWobblesLessThanAPointLeavesNoMark(_ kind: Annotation.Kind) throws {
        _ = NSApplication.shared
        let annotation = ShotAnnotationState(defaults: .init())
        annotation.tool = kind
        let frame = CGRect(x: 0, y: 0, width: 400, height: 300)
        let marks = ShotMarkup()
        let input = ShotEditorDragInput.InputView(.init(
            viewport: AnnotationViewport(image: frame, pixels: CGRect(origin: .zero, size: frame.size)),
            marks: marks, annotation: annotation, captureWidth: frame.width
        ))
        let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = input
        func mouse(_ type: NSEvent.EventType, at point: CGPoint) throws -> NSEvent {
            try #require(NSEvent.mouseEvent(with: type, location: input.convert(point, to: nil), modifierFlags: [],
                                             timestamp: 0, windowNumber: window.windowNumber, context: nil,
                                             eventNumber: 0, clickCount: 1, pressure: 1))
        }

        input.mouseDown(with: try mouse(.leftMouseDown, at: CGPoint(x: 100, y: 100)))
        input.mouseDragged(with: try mouse(.leftMouseDragged, at: CGPoint(x: 100.5, y: 100.25)))
        input.mouseUp(with: try mouse(.leftMouseUp, at: CGPoint(x: 100.5, y: 100.25)))
        #expect(marks.interaction.annotations.isEmpty)
        #expect(marks.interaction.live == nil)
    }

    @Test func theCanvasReceivesShiftChangesAsFirstResponderDuringADrag() throws {
        _ = NSApplication.shared
        let frame = CGRect(x: 0, y: 0, width: 300, height: 200)
        let marks = ShotMarkup()
        let annotation = ShotAnnotationState(defaults: .init())
        annotation.tool = .rectangle
        let input = ShotEditorDragInput.InputView(.init(
            viewport: AnnotationViewport(image: frame, pixels: CGRect(origin: .zero, size: frame.size)),
            marks: marks, annotation: annotation, captureWidth: frame.width
        ))
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 300, height: 200),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = input

        func mouse(_ type: NSEvent.EventType, x: CGFloat, y: CGFloat,
                   flags: NSEvent.ModifierFlags = []) throws -> NSEvent {
            try #require(NSEvent.mouseEvent(with: type, location: CGPoint(x: x, y: y), modifierFlags: flags,
                                             timestamp: 0, windowNumber: window.windowNumber, context: nil,
                                             eventNumber: 0, clickCount: 1, pressure: 1))
        }
        func shift(_ flags: NSEvent.ModifierFlags) throws -> NSEvent {
            try #require(NSEvent.keyEvent(with: .flagsChanged, location: .zero, modifierFlags: flags,
                                            timestamp: 0, windowNumber: window.windowNumber, context: nil,
                                            characters: "", charactersIgnoringModifiers: "", isARepeat: false,
                                            keyCode: 56))
        }

        input.mouseDown(with: try mouse(.leftMouseDown, x: 30, y: 160))
        #expect(window.firstResponder === input)
        input.mouseDragged(with: try mouse(.leftMouseDragged, x: 90, y: 140))
        let free = [CGPoint(x: 0.1, y: 0.2), CGPoint(x: 0.3, y: 0.3)]
        #expect(marks.interaction.live?.points == free)
        window.sendEvent(try shift(.shift))
        let square = try #require(marks.interaction.live)
        #expect(abs(square.boundingRect(in: frame.size).height - 60) < 0.001)
        window.sendEvent(try shift([]))
        #expect(marks.interaction.live?.points == free)
        input.mouseUp(with: try mouse(.leftMouseUp, x: 90, y: 140))
        window.sendEvent(try shift(.shift))
        #expect(marks.history.annotations.first?.points == free)
        #expect(marks.interaction.live == nil)
        marks.stepHistory(redo: false)

        input.mouseDown(with: try mouse(.leftMouseDown, x: 30, y: 160, flags: .shift))
        input.mouseDragged(with: try mouse(.leftMouseDragged, x: 90, y: 140, flags: .shift))
        #expect(marks.interaction.live?.points == square.points)
        input.mouseUp(with: try mouse(.leftMouseUp, x: 90, y: 140, flags: .shift))
        #expect(marks.history.annotations.first?.points == square.points)
    }

    @Test func theFirstClickOnAnInactiveEditorDraws() {
        let input = ShotEditorDragInput.InputView(.init(
            viewport: AnnotationViewport(image: .zero, pixels: .zero), marks: ShotMarkup(),
            annotation: ShotAnnotationState(defaults: .init()), captureWidth: 0
        ))
        #expect(input.acceptsFirstMouse(for: nil))
    }

    @Test func aSubpointMosaicClickEndsWhereItPressedAndCancellationStopsItFromCommitting() throws {
        _ = NSApplication.shared
        let frame = CGRect(x: 0, y: 0, width: 300, height: 200)
        let annotation = ShotAnnotationState(defaults: .init())
        let context = try #require(CGContext(data: nil, width: 300, height: 200, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let bitmap = ShotBitmap(image: try #require(context.makeImage()), displaySize: frame.size)
        let marks = ShotMarkup(mosaicSource: ShotMosaicSource(bitmap: bitmap))
        let input = ShotEditorDragInput.InputView(.init(
            viewport: AnnotationViewport(image: frame, pixels: CGRect(origin: .zero, size: frame.size)),
            marks: marks, annotation: annotation, captureWidth: frame.width
        ))
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 300, height: 200),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = input
        let down = try #require(NSEvent.mouseEvent(with: .leftMouseDown, location: CGPoint(x: 30, y: 160),
                                                  modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
                                                  context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        let up = try #require(NSEvent.mouseEvent(with: .leftMouseUp, location: CGPoint(x: 30.25, y: 159.75),
                                                modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
                                                context: nil, eventNumber: 0, clickCount: 1, pressure: 0))
        let escape = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                                                  windowNumber: window.windowNumber, context: nil, characters: "\u{1b}",
                                                  charactersIgnoringModifiers: "\u{1b}", isARepeat: false, keyCode: 53))

        input.mouseDown(with: down)
        input.mouseUp(with: up)
        #expect(marks.interaction.live == nil && marks.history.annotations.isEmpty)

        annotation.tool = .mosaic
        input.mouseDown(with: down)
        #expect(marks.interaction.live?.kind == .mosaic)
        input.mouseUp(with: up)
        #expect(marks.history.annotations.isEmpty && marks.interaction.live == nil)

        input.mouseDown(with: down)
        window.sendEvent(escape)
        #expect(marks.interaction.live == nil)
        input.mouseUp(with: up)
        #expect(marks.history.annotations.isEmpty)
    }
}
