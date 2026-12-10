import AppKit
import Testing
@testable import plonk

@MainActor
struct ScrollShotInputTests {
    private let region = CGRect(x: -620, y: 175, width: 400, height: 250)
    private let toolbar = CGRect(x: -420, y: 405, width: 196, height: 44)
    private let inside = CGPoint(x: -400, y: 300)
    private let outside = CGPoint(x: -640, y: 300)

    @Test func manualWheelPassesWithItsOriginalGestureDataInsideTheSelection() throws {
        var input = ScrollShotInput(region: region, controls: toolbar)
        var progress = ScrollShotProgress()
        let event = try wheel(at: inside, vertical: -15, horizontal: 6)
        event.setIntegerValueField(.scrollWheelEventScrollPhase, value: 2)
        #expect(input.route(.scrollWheel, event, progress: progress, menuIsOpen: false) == .block)

        progress.receive(.accepted)
        #expect(input.route(.scrollWheel, event, progress: progress, menuIsOpen: false) == .pass)
        #expect(event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) == -15)
        #expect(event.getIntegerValueField(.scrollWheelEventPointDeltaAxis2) == 6)
        #expect(event.getIntegerValueField(.scrollWheelEventScrollPhase) == 2)
        let horizontal = try wheel(at: inside, vertical: 0, horizontal: 6)
        #expect(input.route(.scrollWheel, horizontal, progress: progress, menuIsOpen: false) == .block)

        event.location = CGPoint(x: toolbar.midX, y: toolbar.minY + 2)
        #expect(region.contains(event.location))
        #expect(input.route(.scrollWheel, event, progress: progress, menuIsOpen: false) == .block)
        event.location = outside
        #expect(input.route(.scrollWheel, event, progress: progress, menuIsOpen: false) == .block)
    }

    @Test func automaticModeOnlyPassesTaggedWheelEventsWhileRunning() throws {
        var input = ScrollShotInput(region: region, controls: toolbar)
        var progress = ScrollShotProgress(defaultMode: .automatic)
        progress.receive(.accepted)
        let manual = try wheel(at: inside, vertical: -7)
        let automatic = try #require(ScrollShotInput.automaticWheel(delta: 7, at: inside, source: nil))
        #expect(automatic.location == inside)
        #expect(automatic.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) == -7)
        #expect(automatic.getIntegerValueField(.scrollWheelEventIsContinuous) == 1)
        #expect(automatic.getIntegerValueField(.scrollWheelEventScrollPhase) == 0)
        #expect(automatic.getIntegerValueField(.scrollWheelEventMomentumPhase) == 0)
        #expect(input.route(.scrollWheel, manual, progress: progress, menuIsOpen: false) == .block)
        #expect(input.route(.scrollWheel, automatic, progress: progress, menuIsOpen: false) == .pass)
        #expect(input.route(.scrollWheel, automatic, progress: progress, menuIsOpen: true) == .block)

        progress.receive(.rejected, observation: .batch(points: 16))
        #expect(input.route(.scrollWheel, automatic, progress: progress, menuIsOpen: false) == .block)
        progress.select(.manual)
        #expect(input.route(.scrollWheel, automatic, progress: progress, menuIsOpen: false) == .block)
        #expect(input.route(.scrollWheel, manual, progress: progress, menuIsOpen: false) == .pass)
    }

    @Test func toolbarRetainsItsClickUntilMouseUpAndRightClickOpensOnlyTheSelectionMenu() throws {
        var input = ScrollShotInput(region: region, controls: toolbar)
        var progress = ScrollShotProgress()
        let event = try #require(CGEvent(source: nil))
        event.location = inside
        #expect(input.route(.rightMouseDown, event, progress: progress, menuIsOpen: false) == .block)
        progress.receive(.accepted)
        #expect(input.route(.rightMouseDown, event, progress: progress, menuIsOpen: false) == .openModeMenu)
        #expect(input.route(.leftMouseDown, event, progress: progress, menuIsOpen: true) == .pass)
        #expect(input.route(.leftMouseDown, event, progress: progress, menuIsOpen: false) == .block)

        event.location = CGPoint(x: toolbar.midX, y: toolbar.midY)
        #expect(input.route(.leftMouseDown, event, progress: progress, menuIsOpen: false) == .pass)
        event.location = outside
        #expect(input.route(.leftMouseDragged, event, progress: progress, menuIsOpen: false) == .pass)
        #expect(input.route(.leftMouseUp, event, progress: progress, menuIsOpen: false) == .pass)
        #expect(input.route(.leftMouseUp, event, progress: progress, menuIsOpen: false) == .block)
        #expect(input.route(.rightMouseDown, event, progress: progress, menuIsOpen: false) == .block)
    }

    @Test func automaticPointAvoidsTheControls() throws {
        let center = CGPoint(x: region.midX, y: region.midY)
        #expect(ScrollShotInput(region: region, controls: toolbar).automaticPoint == center)
        let overlapping = toolbar.offsetBy(dx: -140, dy: -125)
        #expect(overlapping.contains(center))
        let point = try #require(ScrollShotInput(region: region, controls: overlapping).automaticPoint)
        #expect(region.contains(point))
        #expect(!overlapping.contains(point))
        #expect(ScrollShotInput(region: region, controls: region).automaticPoint == nil)
    }

    private func wheel(at point: CGPoint, vertical: Int32, horizontal: Int32 = 0) throws -> CGEvent {
        let event = try #require(CGEvent(scrollWheelEvent2Source: nil, units: .pixel,
                                         wheelCount: 2, wheel1: vertical, wheel2: horizontal, wheel3: 0))
        event.location = point
        return event
    }
}
