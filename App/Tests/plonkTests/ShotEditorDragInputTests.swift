import AppKit
import Testing
@testable import plonk

@MainActor
struct ShotEditorDragInputTests {
    @Test func theCanvasReceivesShiftChangesAsFirstResponderDuringADrag() throws {
        _ = NSApplication.shared
        var startPoint: CGPoint?
        var dragPoint: CGPoint?
        var endPoint: CGPoint?
        var shiftChanges: [Bool] = []
        var dragShift: Bool?
        var endShift: Bool?
        let input = ShotEditorDragInput.InputView(.init(
            minimumDistance: 1,
            onBegin: { point in
                startPoint = point
                return true
            },
            onDrag: { point, shift in
                dragPoint = point
                dragShift = shift
            },
            onEnd: { point, shift in
                endPoint = point
                endShift = shift
            },
            onShiftChange: { shiftChanges.append($0) },
            onCancel: {}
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
        let input = ShotEditorDragInput.InputView(.init(minimumDistance: 1, onBegin: { _ in true },
                                                         onDrag: { _, _ in }, onEnd: { _, _ in },
                                                         onShiftChange: { _ in }, onCancel: {}))
        #expect(input.acceptsFirstMouse(for: nil))
    }

    @Test func aMosaicCanFinishASubpointDragAndCancellationStopsItFromCommitting() throws {
        _ = NSApplication.shared
        var acceptsStart = false
        var endPoints: [CGPoint] = []
        var cancellations = 0
        let input = ShotEditorDragInput.InputView(.init(
            minimumDistance: 0, onBegin: { _ in acceptsStart },
            onDrag: { _, _ in }, onEnd: { point, _ in endPoints.append(point) },
            onShiftChange: { _ in }, onCancel: { cancellations += 1 }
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
        #expect(endPoints.isEmpty && cancellations == 0)

        acceptsStart = true
        input.mouseDown(with: down)
        input.mouseUp(with: up)
        #expect(endPoints == [CGPoint(x: 30.25, y: 40.25)])

        input.mouseDown(with: down)
        window.sendEvent(escape)
        input.mouseUp(with: up)
        #expect(endPoints.count == 1 && cancellations == 1)
    }
}
