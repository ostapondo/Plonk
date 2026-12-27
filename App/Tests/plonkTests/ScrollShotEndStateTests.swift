import CoreMedia
import Testing

@testable import plonk

struct ScrollShotEndStateTests {
    private let start: UInt64 = 100
    private let threeSeconds = CMClockConvertHostTimeToSystemUnits(CMTime(value: 3, timescale: 1))
    private let batch = ScrollShotAutoCycle.Observation.batch(points: 16)

    @Test func missingScrollbarFallsBackToResumableManualScrolling() {
        var state = ScrollShotEndState()
        var progress = ScrollShotProgress(defaultMode: .automatic)
        progress.receive(.accepted)
        let deadline = start + threeSeconds
        #expect(state.observe(batch, at: start) == .pending)
        state.record(nil, window: 1, at: start)
        #expect(state.observe(batch, at: deadline - 1) == .pending)
        let end = state.observe(batch, at: deadline)
        #expect(end == .stalled)
        let reason = progress.receive(.unchanged, observation: batch, end: end)
        #expect(reason == .stalled)
        #expect(progress.mode == .manual)
        #expect(!progress.canPostAutomatically)
        #expect(progress.canPassManualScroll)
        #expect(progress.isCapturing)
        #expect(progress.canOutput)
        #expect(!progress.requiresReference)
        #expect(progress.receive(.unchanged) == nil)
        progress.select(.automatic)
        #expect(progress.canPostAutomatically)
    }

    @Test func movingScrollbarKeepsIdenticalFramesScrollingUntilThePositionStops() {
        var state = ScrollShotEndState()
        state.record(.init(value: 0.1, maximum: 1), window: 1, at: start)
        #expect(state.observe(batch, at: start) == .pending)
        let moved = start + threeSeconds - 1
        state.record(.init(value: 0.2, maximum: 1), window: 1, at: moved)
        #expect(state.observe(batch, at: moved) == .pending)
        state.record(.init(value: 0.2, maximum: 1), window: 1, at: moved + threeSeconds)
        #expect(state.observe(batch, at: moved + threeSeconds) == .stalled)
    }

    @Test func manualFramesEmptyBatchesAndRetriesCannotTriggerFallback() {
        var state = ScrollShotEndState()
        let inactive: [ScrollShotAutoCycle.Observation?] = [nil, .batch(points: 0), .retry]
        for observation in inactive {
            #expect(state.observe(batch, at: start) == .pending)
            #expect(state.observe(observation, at: start + threeSeconds) == .pending)
            #expect(state.observe(batch, at: start + threeSeconds + 1) == .pending)
            state = ScrollShotEndState()
        }
    }

    @Test func confirmedBottomTakesPriorityOverAStallOnALaterStableFrame() {
        var state = ScrollShotEndState()
        let bottom = VerticalScrollPosition(value: 1, maximum: 1)
        #expect(state.observe(batch, at: start) == .pending)
        state.record(bottom, window: 2, at: start)
        #expect(state.observe(batch, at: start + threeSeconds / 2) == .pending)
        state.record(bottom, window: 2, at: start + threeSeconds / 2)
        #expect(state.observe(batch, at: start + threeSeconds / 2) == .pending)
        let decision = state.observe(batch, at: start + threeSeconds)
        #expect(decision == .bottom)
        var progress = ScrollShotProgress(defaultMode: .automatic)
        progress.receive(.accepted)
        progress.receive(.unchanged, observation: batch, end: decision)
        #expect(progress.phase == .bottom)
        #expect(!progress.canPassManualScroll)
        #expect(!progress.canSwitch(to: .manual))
    }

    @Test func differentWindowsOrMissingReadingsCannotConfirmBottom() {
        var state = ScrollShotEndState()
        let bottom = VerticalScrollPosition(value: 1, maximum: 1)
        state.record(bottom, window: 1, at: start)
        state.record(bottom, window: 2, at: start + 1)
        #expect(state.observe(nil, at: start + threeSeconds) == .pending)
        state.record(nil, window: 2, at: start + threeSeconds)
        state.record(bottom, window: 2, at: start + threeSeconds + 1)
        #expect(state.observe(nil, at: start + 2 * threeSeconds) == .pending)
    }
}
