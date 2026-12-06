import Testing
@testable import plonk

struct ScrollShotProgressTests {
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
