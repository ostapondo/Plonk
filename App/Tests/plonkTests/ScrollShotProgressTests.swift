import Foundation
import Testing

@testable import plonk

struct ScrollShotProgressTests {
    @Test func scrollingDefaultsToManualAndPreservesTheSavedMode() throws {
        #expect(try Config.decode(Data("{}".utf8)).shotScrollMode == .manual)
        var config = Config()
        config.shotScrollMode = .automatic
        let saved = try Config.decode(JSONEncoder().encode(config))
        var progress = ScrollShotProgress(defaultMode: saved.shotScrollMode)
        progress.receive(.accepted)
        progress.select(.manual)
        #expect(progress.mode == .manual)
        #expect(saved.shotScrollMode == .automatic)
    }

    @Test func automaticScrollingContinuesThroughIdenticalFrames() {
        var progress = ScrollShotProgress(defaultMode: .automatic)
        #expect(!progress.canPostAutomatically)
        #expect(!progress.canOpenModeMenu)
        progress.receive(.accepted)
        #expect(progress.mode == .automatic)
        #expect(progress.canPostAutomatically)
        #expect(!progress.canPassManualScroll)

        for _ in 0..<12 {
            let reason = progress.receive(.unchanged, observation: .batch(points: 16))
            #expect(reason == nil)
        }
        #expect(progress.mode == .automatic)
        #expect(progress.canPostAutomatically)
        #expect(progress.canOutput)
    }

    @Test func automaticRetriesInPlaceAndThenAllowsManualRecovery() {
        var progress = ScrollShotProgress(defaultMode: .automatic)
        progress.receive(.accepted)
        progress.receive(.rejected, observation: .batch(points: 16))
        #expect(progress.phase == .retrying)
        #expect(!progress.canPostAutomatically)
        #expect(progress.canSwitch(to: .manual))
        progress.receive(.unchanged, observation: .retry)
        #expect(progress.canPostAutomatically)

        progress.receive(.rejected, observation: .batch(points: 16))
        for _ in 0..<2 { progress.receive(.rejected, observation: .retry) }
        let reason = progress.receive(.rejected, observation: .retry)
        #expect(reason == .unmatched)
        #expect(progress.mode == .manual)
        #expect(progress.phase == .paused)
        #expect(!progress.canSwitch(to: .automatic))
        #expect(progress.canOpenModeMenu)
        progress.receive(.unchanged)
        #expect(progress.canSwitch(to: .automatic))
    }

    @Test func unchangedFramesDoNotCountTowardsTheRejectedCheckLimit() {
        var progress = ScrollShotProgress(defaultMode: .automatic)
        progress.receive(.accepted)
        for _ in 0..<7 {
            let rejection = progress.receive(.rejected, observation: .batch(points: 16))
            #expect(rejection == nil)
            let retry = progress.receive(.unchanged, observation: .retry)
            #expect(retry == nil)
            #expect(progress.canPostAutomatically)
        }
        let reason = progress.receive(.rejected, observation: .batch(points: 16))
        #expect(reason == .unmatched)
        #expect(progress.mode == .manual)
        #expect(progress.phase == .paused)
    }

    @Test func switchingDuringRetryPreservesTheNeedToRecover() {
        var progress = ScrollShotProgress(defaultMode: .automatic)
        progress.receive(.accepted)
        progress.receive(.rejected, observation: .batch(points: 16))
        progress.select(.manual)
        #expect(progress.phase == .paused)
        #expect(progress.canPassManualScroll)
        #expect(!progress.canSwitch(to: .automatic))
    }

    @Test func losingTheTargetPreservesOutputAndStopsAutomaticInput() {
        var progress = ScrollShotProgress(defaultMode: .automatic)
        progress.receive(.accepted)
        progress.targetLeft()
        progress.receive(.unchanged)
        #expect(progress.mode == .manual)
        #expect(progress.canOutput)
        #expect(progress.canPassManualScroll)
        #expect(progress.requiresReference)
        progress.resumedManualInput()
        #expect(!progress.requiresReference)
    }

    @Test func preparationBlocksOutputAndScrolling() {
        var progress = ScrollShotProgress()
        #expect(!progress.canPassManualScroll)
        let blocked = progress.beginOutput()
        #expect(!blocked)
        let disposition = progress.interrupt()
        #expect(disposition == .restoreSelection)
    }

    @Test func pauseKeepsScrollingAndCanResumeAtTheAcceptedFrame() {
        var progress = ScrollShotProgress()
        progress.receive(.accepted)
        #expect(progress.phase == .scrolling)
        let paused = progress.receive(.rejected)
        #expect(paused == .unmatched)
        #expect(progress.phase == .paused)
        #expect(progress.canPassManualScroll)
        let again = progress.receive(.rejected)
        #expect(again == nil)
        progress.receive(.unchanged)
        #expect(progress.phase == .scrolling)
    }

    @Test(arguments: ShotScrollMode.allCases)
    func confirmedBottomStopsBothScrollModesAndKeepsOutput(mode: ShotScrollMode) {
        var progress = ScrollShotProgress(defaultMode: mode)
        progress.receive(.accepted)
        progress.reachBottom()
        progress.receive(.accepted)
        #expect(progress.phase == .bottom)
        #expect(!progress.isCapturing)
        #expect(!progress.canPassManualScroll)
        #expect(!progress.canPostAutomatically)
        #expect(!progress.canOpenModeMenu)
        let began = progress.beginOutput()
        #expect(began)
    }

    @Test func reachingBottomWhilePausedStillRequiresRecovery() {
        var progress = ScrollShotProgress()
        progress.receive(.accepted)
        progress.receive(.rejected)
        progress.reachBottom()
        #expect(progress.phase == .paused)
        #expect(progress.requiresReference)
        #expect(progress.canPassManualScroll)
    }

    @Test func limitAndInterruptionKeepOutputAvailableAndBlockScrolling() {
        var limit = ScrollShotProgress()
        limit.receive(.accepted)
        limit.receive(.full)
        limit.receive(.accepted)
        #expect(limit.phase == .limit)
        #expect(!limit.canPassManualScroll)
        let availableAtLimit = limit.beginOutput()
        #expect(availableAtLimit)

        var interruption = ScrollShotProgress()
        interruption.receive(.accepted)
        let disposition = interruption.interrupt()
        #expect(disposition == .keepResult)
        interruption.receive(.accepted)
        #expect(interruption.phase == .interrupted)
        #expect(!interruption.canPassManualScroll)
        let availableAfterInterruption = interruption.beginOutput()
        #expect(availableAfterInterruption)
    }

    @Test func outputCanOnlyStartOnceAndLateUpdatesAreIgnored() {
        var progress = ScrollShotProgress()
        progress.receive(.accepted)
        let began = progress.beginOutput()
        #expect(began)
        let blocked = progress.beginOutput()
        #expect(!blocked)
        #expect(!progress.canPassManualScroll)
        progress.receive(.rejected)
        #expect(progress.phase == .generating)
    }
}
