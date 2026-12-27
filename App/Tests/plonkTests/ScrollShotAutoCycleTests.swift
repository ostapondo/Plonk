import CoreGraphics
import Testing

@testable import plonk

struct ScrollShotAutoCycleTests {
    @Test func samplingAndMatchingAllowContinuousWheelInput() {
        let start: UInt64 = 100
        let interval = ScrollShotAutoCycle.sampleInterval
        let tick = interval / 12
        var cycle = ScrollShotAutoCycle(height: 300, now: start)
        for index in 0..<36 {
            let time = start + UInt64(index) * tick
            if index % 12 == 0, index > 0 {
                let frame = start + UInt64(index / 12) * interval
                #expect(cycle.observe(displayTime: frame - 1) == nil)
                #expect(cycle.observe(displayTime: frame) != nil)
                #expect(cycle.observe(displayTime: frame + 1) == nil)
            }
            #expect(post(&cycle, at: time, ticks: 1) == 3)
            if index % 12 == 3, index > 12 {
                let frame = start + UInt64(index / 12) * interval
                cycle.resolve(retry: false, displayTime: frame, now: time)
            }
        }
    }

    @Test(arguments: [(32.0, 11), (100.0, 35), (300.0, 105), (1_000.0, 350)])
    func travelLimitKeepsInputThatWasTooRecentForTheFrame(height: Double, limit: Int) {
        let start: UInt64 = 100
        let frame = start + ScrollShotAutoCycle.sampleInterval
        var cycle = ScrollShotAutoCycle(height: height, now: start)
        let settled = post(&cycle, at: start, ticks: 4)
        #expect(settled > 0)
        let recent = post(&cycle, at: frame - 1)
        #expect(settled + recent == limit)
        #expect(cycle.nextDelta() == 0)
        #expect(cycle.observe(displayTime: frame) == .batch(points: settled))
        #expect(cycle.nextDelta() == 0)
        cycle.resolve(retry: false, displayTime: frame, now: frame + 1)
        #expect(post(&cycle, at: frame + 1) == settled)
        #expect(cycle.nextDelta() == 0)
    }

    @Test func retryRequiresALaterObservationWithNoAdditionalWheelInput() {
        let start: UInt64 = 100
        let frame = start + ScrollShotAutoCycle.sampleInterval
        var cycle = ScrollShotAutoCycle(height: 300, now: start)
        let initial = post(&cycle, at: start, ticks: 12)
        #expect(cycle.observe(displayTime: frame) == .batch(points: initial))
        #expect(post(&cycle, at: frame + 1) == 105 - initial)
        let resolvedAt = frame + 2
        cycle.resolve(retry: true, displayTime: frame, now: resolvedAt)
        #expect(cycle.nextDelta() == 0)
        let retryFrame = resolvedAt + ScrollShotAutoCycle.retryInterval
        #expect(cycle.observe(displayTime: retryFrame - 1) == nil)
        #expect(cycle.observe(displayTime: retryFrame) == .retry)
        #expect(cycle.nextDelta() == 0)
        cycle.resolve(retry: false, displayTime: retryFrame, now: retryFrame)
        #expect(post(&cycle, at: retryFrame + 1) == 105)
    }

    @Test func aMissingFrameTimesOutWhileAMatchInProgressDoesNot() {
        let start: UInt64 = 100
        var cycle = ScrollShotAutoCycle(height: 300, now: start)
        let deadline = start + ScrollShotAutoCycle.frameTimeout
        _ = post(&cycle, at: start)
        #expect(!cycle.hasTimedOut(at: deadline - 1))
        #expect(cycle.hasTimedOut(at: deadline))
        let frame = start + ScrollShotAutoCycle.sampleInterval
        #expect(cycle.observe(displayTime: frame) != nil)
        #expect(!cycle.hasTimedOut(at: deadline))
        cycle.resolve(retry: false, displayTime: frame, now: deadline)
        #expect(!cycle.hasTimedOut(at: deadline))
        #expect(cycle.hasTimedOut(at: deadline + ScrollShotAutoCycle.frameTimeout))
    }

    @Test(arguments: [false, true])
    func closingTheMenuRechecksPendingInput(hasStartedMatching: Bool) {
        let start: UInt64 = 100
        let frame = start + ScrollShotAutoCycle.sampleInterval
        var cycle = ScrollShotAutoCycle(height: 300, now: start)
        let points = post(&cycle, at: start)
        if hasStartedMatching {
            #expect(cycle.observe(displayTime: frame) == .batch(points: points))
        }
        let resumedAt = frame + ScrollShotAutoCycle.frameTimeout
        cycle.resume(at: resumedAt)
        #expect(!cycle.hasTimedOut(at: resumedAt))
        #expect(cycle.nextDelta() == 0)
        let fresh = resumedAt + ScrollShotAutoCycle.settleTime
        #expect(cycle.observe(displayTime: fresh - 1) == nil)
        #expect(cycle.observe(displayTime: fresh) == .batch(points: points))
    }

    private func post(_ cycle: inout ScrollShotAutoCycle, at time: UInt64, ticks: Int = 120) -> Int {
        var total = 0
        for _ in 0..<ticks {
            let points = cycle.nextDelta()
            guard points > 0 else { continue }
            total += points
            cycle.didPost(points, at: time)
        }
        return total
    }
}
