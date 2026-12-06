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

    @Test func automaticStartsAfterFirstFrameAndStopsAfterThreeEffectiveChecks() {
        var progress = ScrollShotProgress(defaultMode: .automatic)
        #expect(!progress.canPostAutomatically)
        #expect(!progress.canOpenModeMenu)
        progress.receive(.accepted)
        #expect(progress.mode == .automatic)
        #expect(progress.canPostAutomatically)
        #expect(!progress.canForwardScroll)

        for _ in 0..<2 { progress.receive(.unchanged, attemptedScroll: true) }
        for _ in 0..<4 { progress.receive(.unchanged) }
        #expect(progress.mode == .automatic)

        progress.receive(.unchanged, attemptedScroll: true)
        #expect(progress.mode == .manual)
        #expect(progress.status == .shotScrollManual)
        #expect(progress.canForwardScroll)
    }

    @Test func automaticRetriesInPlaceAndThenAllowsManualRecovery() {
        var progress = ScrollShotProgress(defaultMode: .automatic)
        progress.receive(.accepted)
        progress.receive(.rejected)
        #expect(progress.phase == .retrying)
        #expect(!progress.canPostAutomatically)
        #expect(progress.canSwitch(to: .manual))
        progress.receive(.unchanged)
        #expect(progress.canPostAutomatically)

        for _ in 0..<4 { progress.receive(.rejected) }
        #expect(progress.mode == .manual)
        #expect(progress.phase == .paused)
        #expect(!progress.canSwitch(to: .automatic))
        #expect(progress.canOpenModeMenu)
        progress.receive(.unchanged)
        #expect(progress.canSwitch(to: .automatic))
    }

    @Test func alternatingRetriesStopAtEightChecksWithoutAnAppend() {
        var progress = ScrollShotProgress(defaultMode: .automatic)
        progress.receive(.accepted)
        for _ in 0..<3 {
            progress.receive(.rejected)
            progress.receive(.unchanged)
        }
        progress.receive(.rejected)
        #expect(progress.mode == .automatic)
        progress.receive(.unchanged)
        #expect(progress.mode == .manual)
        #expect(progress.phase == .paused)
    }

    @Test func switchingDuringRetryPreservesTheNeedToRecover() {
        var progress = ScrollShotProgress(defaultMode: .automatic)
        progress.receive(.accepted)
        progress.receive(.rejected)
        progress.select(.manual)
        #expect(progress.phase == .paused)
        #expect(progress.canForwardScroll)
        #expect(!progress.canSwitch(to: .automatic))
    }

    @Test func losingTheTargetPreservesOutputAndStopsAutomaticInput() {
        var progress = ScrollShotProgress(defaultMode: .automatic)
        progress.receive(.accepted)
        progress.targetLeft()
        progress.receive(.unchanged)
        #expect(progress.mode == .manual)
        #expect(progress.status == .shotScrollTargetLeft)
        #expect(progress.canOutput)
        #expect(progress.canForwardScroll)
        #expect(progress.waitsForReference(for: .accepted))
        progress.resumedManualInput()
        #expect(!progress.waitsForReference(for: .accepted))
    }

    @Test func preparationBlocksOutputAndScrolling() {
        var progress = ScrollShotProgress()
        #expect(!progress.canForwardScroll)
        let blocked = progress.beginOutput()
        #expect(!blocked)
        let disposition = progress.interrupt()
        #expect(disposition == .restoreSelection)
    }

    @Test func pauseKeepsScrollingAndCanResumeAtTheAcceptedFrame() {
        var progress = ScrollShotProgress()
        progress.receive(.accepted)
        #expect(progress.phase == .scrolling)
        progress.receive(.rejected)
        #expect(progress.phase == .paused)
        #expect(progress.canForwardScroll)
        progress.receive(.unchanged)
        #expect(progress.phase == .scrolling)
    }

    @Test func limitAndInterruptionKeepOutputAvailableAndStopForwarding() {
        var limit = ScrollShotProgress()
        limit.receive(.accepted)
        limit.receive(.full)
        limit.receive(.accepted)
        #expect(limit.phase == .limit)
        #expect(!limit.canForwardScroll)
        let availableAtLimit = limit.beginOutput()
        #expect(availableAtLimit)

        var interruption = ScrollShotProgress()
        interruption.receive(.accepted)
        let disposition = interruption.interrupt()
        #expect(disposition == .keepResult)
        interruption.receive(.accepted)
        #expect(interruption.phase == .interrupted)
        #expect(!interruption.canForwardScroll)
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
        #expect(!progress.canForwardScroll)
        progress.receive(.rejected)
        #expect(progress.phase == .generating)
    }
}
