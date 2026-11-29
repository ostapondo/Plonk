import AppKit
import Testing
@testable import plonk

@MainActor
struct ShotEditorDragInputTests {
    @Test(arguments: [Annotation.Kind.line, .arrow])
    func lineGestureStartsInsideTheImageAndKeepsTheMouseDownStyle(_ kind: Annotation.Kind) throws {
        _ = NSApplication.shared
        let annotation = ShotAnnotationState(defaults: .init())
        annotation.tool = kind
        let frame = CGRect(x: 0, y: 50, width: 400, height: 200)
        var history = AnnotationHistory()
        let input = ShotEditorDragInput.InputView(.init(
            imageFrame: frame, minimumDragDistance: 0,
            onBegin: {
                annotation.beginMark(in: &history, at: ImageFit.unitPoint($0, in: frame), viewWidth: frame.width)
            },
            onDrag: { point, _ in history.drag(to: ImageFit.unitPoint(point, in: frame)) },
            onEnd: { point, _ in history.end(at: ImageFit.unitPoint(point, in: frame)) },
            onShiftChange: { _ in }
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
        #expect(history.annotations.isEmpty)

        input.mouseDown(with: try mouse(.leftMouseDown, at: start))
        let keyPath = AnnotationStyles.path(for: kind)
        annotation.styles[keyPath: keyPath] = .init(width: 8, color: .blue)
        let bend = CGPoint(x: 100.5, y: 100)
        input.mouseDragged(with: try mouse(.leftMouseDragged, at: bend))
        #expect(history.live?.points.last == ImageFit.unitPoint(bend, in: frame))
        let end = CGPoint(x: 300, y: 260)
        input.mouseUp(with: try mouse(.leftMouseUp, at: end))
        let mark = try #require(history.annotations.first)
        #expect(mark.points == [ImageFit.unitPoint(start, in: frame), ImageFit.unitPoint(end, in: frame)])
        #expect(mark.colorIndex == AnnotationColor.red.index)
        #expect(mark.width * frame.width == 4)
        #expect(history.live == nil)
    }

    @Test(arguments: [Annotation.Kind.line, .arrow])
    func aClickThatWobblesLessThanAPointLeavesNoMark(_ kind: Annotation.Kind) throws {
        _ = NSApplication.shared
        let annotation = ShotAnnotationState(defaults: .init())
        annotation.tool = kind
        let frame = CGRect(x: 0, y: 0, width: 400, height: 300)
        var history = AnnotationHistory()
        let input = ShotEditorDragInput.InputView(.init(
            imageFrame: frame, minimumDragDistance: 0,
            onBegin: {
                annotation.beginMark(in: &history, at: ImageFit.unitPoint($0, in: frame), viewWidth: frame.width)
            },
            onDrag: { point, _ in history.drag(to: ImageFit.unitPoint(point, in: frame)) },
            onEnd: { point, _ in history.end(at: ImageFit.unitPoint(point, in: frame)) },
            onShiftChange: { _ in }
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
        #expect(history.annotations.isEmpty)
        #expect(history.live == nil)
    }

    @Test func theCanvasReceivesShiftChangesAsFirstResponderDuringADrag() throws {
        _ = NSApplication.shared
        var startPoint: CGPoint?
        var dragPoint: CGPoint?
        var endPoint: CGPoint?
        var shiftChanges: [Bool] = []
        var dragShift: Bool?
        var endShift: Bool?
        let input = ShotEditorDragInput.InputView(.init(
            imageFrame: CGRect(x: 0, y: 0, width: 300, height: 200), minimumDragDistance: 1,
            onBegin: { startPoint = $0 },
            onDrag: { point, shift in
                dragPoint = point
                dragShift = shift
            },
            onEnd: { point, shift in
                endPoint = point
                endShift = shift
            },
            onShiftChange: { shiftChanges.append($0) }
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
        window.sendEvent(try shift(.shift))
        window.sendEvent(try shift([]))
        #expect(shiftChanges == [true, false])
        #expect(startPoint == CGPoint(x: 30, y: 40))
        #expect(dragPoint == CGPoint(x: 90, y: 60))

        input.mouseUp(with: try mouse(.leftMouseUp, x: 90, y: 140))
        window.sendEvent(try shift(.shift))
        #expect(endPoint == dragPoint)
        #expect(shiftChanges == [true, false])
        #expect(dragShift == false)
        #expect(endShift == false)

        input.mouseDown(with: try mouse(.leftMouseDown, x: 30, y: 160, flags: .shift))
        input.mouseDragged(with: try mouse(.leftMouseDragged, x: 90, y: 140, flags: .shift))
        #expect(dragShift == true)
        input.mouseUp(with: try mouse(.leftMouseUp, x: 90, y: 140, flags: .shift))
        #expect(endShift == true)
    }

    @Test func theFirstClickOnAnInactiveEditorDraws() {
        let input = ShotEditorDragInput.InputView(.init(
            imageFrame: .zero, minimumDragDistance: 1, onBegin: { _ in },
            onDrag: { _, _ in }, onEnd: { _, _ in }, onShiftChange: { _ in }
        ))
        #expect(input.acceptsFirstMouse(for: nil))
    }
}
