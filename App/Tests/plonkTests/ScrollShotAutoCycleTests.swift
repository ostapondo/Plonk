import CoreGraphics
import Testing
@testable import plonk

struct ScrollShotAutoCycleTests {
    @Test(arguments: [(32.0, 11), (100.0, 16), (300.0, 36), (1_000.0, 96)])
    func oneBatchWaitsForANewObservationBeforeSendingMore(height: Double, expectedPoints: Int) {
        var cycle = ScrollShotAutoCycle(height: height)
        let lastPost: UInt64 = 100
        let points = sendBatch(&cycle, at: lastPost)
        #expect(points == expectedPoints)
        let latestStale = lastPost + ScrollShotAutoCycle.settleTime
        let stale = cycle.observe(displayTime: latestStale)
        #expect(stale == nil)
        let observed = cycle.observe(displayTime: latestStale + 1)
        #expect(observed == .batch(points: expectedPoints))
        let delayed = cycle.nextDelta()
        #expect(delayed == 0)
        let repeated = cycle.observe(displayTime: latestStale + 2)
        #expect(repeated == nil)
        cycle.resolve(retry: false, displayTime: latestStale + 1, now: latestStale + 2)
        let resumed = cycle.nextDelta()
        #expect(resumed > 0)
    }

    @Test func retryRequiresALaterObservationWithNoAdditionalWheelInput() {
        var cycle = ScrollShotAutoCycle(height: 300)
        _ = sendBatch(&cycle, at: 100)
        let rejectedFrame = 101 + ScrollShotAutoCycle.settleTime
        let initial = cycle.observe(displayTime: rejectedFrame)
        #expect(initial == .batch(points: 36))
        cycle.resolve(retry: true, displayTime: rejectedFrame, now: rejectedFrame)
        let wheel = cycle.nextDelta()
        #expect(wheel == 0)
        let repeated = cycle.observe(displayTime: rejectedFrame)
        #expect(repeated == nil)
        let fresh = cycle.observe(displayTime: rejectedFrame + ScrollShotAutoCycle.retryInterval + 1)
        #expect(fresh == .retry)
    }

    @Test func aMissingFrameTimesOutWhileAMatchInProgressDoesNot() {
        var cycle = ScrollShotAutoCycle(height: 300)
        let lastPost: UInt64 = 100
        _ = sendBatch(&cycle, at: lastPost)
        let deadline = lastPost + ScrollShotAutoCycle.frameTimeout
        #expect(!cycle.hasTimedOut(at: deadline - 1))
        #expect(cycle.hasTimedOut(at: deadline))
        _ = cycle.observe(displayTime: lastPost + ScrollShotAutoCycle.settleTime + 1)
        #expect(!cycle.hasTimedOut(at: deadline))
    }

    @Test(arguments: [false, true])
    func closingTheMenuRechecksThePendingBatch(hasStartedMatching: Bool) {
        var cycle = ScrollShotAutoCycle(height: 300)
        let lastPost: UInt64 = 100
        let points = sendBatch(&cycle, at: lastPost)
        let firstSettledFrame = lastPost + ScrollShotAutoCycle.settleTime + 1
        if hasStartedMatching {
            #expect(cycle.observe(displayTime: firstSettledFrame) == .batch(points: points))
        }
        let resumedAt = firstSettledFrame + ScrollShotAutoCycle.frameTimeout
        cycle.resume(at: resumedAt)
        #expect(!cycle.hasTimedOut(at: resumedAt))
        #expect(cycle.nextDelta() == 0)
        let latestStale = resumedAt + ScrollShotAutoCycle.settleTime
        #expect(cycle.observe(displayTime: latestStale) == nil)
        #expect(cycle.observe(displayTime: latestStale + 1) == .batch(points: points))
    }

    private func sendBatch(_ cycle: inout ScrollShotAutoCycle, at time: UInt64) -> Int {
        var total = 0
        for _ in 0..<60 {
            let points = cycle.nextDelta()
            guard points > 0 else { break }
            total += points
            cycle.didPost(points, at: time)
        }
        return total
    }
}
