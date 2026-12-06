import CoreGraphics
import Testing
@testable import plonk

struct ScrollShotWheelTests {
    private let region = CGRect(x: -620, y: 175, width: 400, height: 250)
    private let targets = [
        WindowServer.Window(id: 42, pid: 8, bounds: CGRect(x: -650, y: 125, width: 500, height: 360),
                            onScreen: true, ownerName: "", title: ""),
        WindowServer.Window(id: 77, pid: 9, bounds: CGRect(x: -700, y: 100, width: 570, height: 420),
                            onScreen: true, ownerName: "", title: ""),
    ]

    @Test func automaticWheelUsesContinuousVerticalPixelsWithoutGesturePhases() throws {
        let center = CGPoint(x: region.midX, y: region.midY)
        let input = try #require(ScrollShotWheel.automatic(delta: 7, at: center))
        #expect(ScrollShotWheel.target(at: center, in: targets)?.pid == 8)
        #expect(input.location == center)
        #expect(input.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) == -7)
        #expect(input.getIntegerValueField(.scrollWheelEventPointDeltaAxis2) == 0)
        #expect(input.getIntegerValueField(.scrollWheelEventIsContinuous) == 1)
        #expect(input.getIntegerValueField(.scrollWheelEventScrollPhase) == 0)
        #expect(input.getIntegerValueField(.scrollWheelEventMomentumPhase) == 0)
    }

    @Test func selectsTheFrontmostTargetAndPreservesVerticalGestureData() throws {
        let event = try wheel(at: CGPoint(x: -400, y: 300))
        let delivery = try #require(ScrollShotWheel.delivery(for: event, in: region, targets: targets))

        #expect(delivery.pid == 8)
        #expect(delivery.event.location == event.location)
        #expect(delivery.event.getIntegerValueField(.scrollWheelEventDeltaAxis2) == 0)
        #expect(delivery.event.getIntegerValueField(.scrollWheelEventPointDeltaAxis2) == 0)
        #expect(delivery.event.getIntegerValueField(.scrollWheelEventFixedPtDeltaAxis2) == 0)
        #expect(delivery.event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1)
                == event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1))
        #expect(delivery.event.getIntegerValueField(.scrollWheelEventScrollPhase) == 2)
        #expect(event.getIntegerValueField(.scrollWheelEventPointDeltaAxis2) != 0)
    }

    @Test func ignoresEventsOutsideTheSelectionOrWithoutAnUnderlyingWindow() throws {
        let outside = try wheel(at: CGPoint(x: -640, y: 300))
        let inside = try wheel(at: CGPoint(x: -400, y: 300))
        #expect(ScrollShotWheel.delivery(for: outside, in: region, targets: targets) == nil)
        #expect(ScrollShotWheel.delivery(for: inside, in: region, targets: []) == nil)
    }

    private func wheel(at point: CGPoint) throws -> CGEvent {
        let event = try #require(CGEvent(scrollWheelEvent2Source: nil, units: .pixel,
                                         wheelCount: 2, wheel1: -15, wheel2: 6, wheel3: 0))
        event.location = point
        event.setIntegerValueField(.scrollWheelEventScrollPhase, value: 2)
        return event
    }
}
