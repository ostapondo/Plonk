import Foundation
import Testing

@testable import plonk

@MainActor
struct SettingsNumberEditTests {
    @Test func onlyTheLastEditIsSavedAfterFourHundredMilliseconds() async throws {
        let clock = ContinuousClock()
        let field = SettingsNumberEdit(NumberInputDraft(value: 4))
        var writes: [(Decimal, ContinuousClock.Instant)] = []
        let commit: (Decimal) -> Void = { writes.append(($0, clock.now)) }
        field.draft.edit("1")
        field.changed(commit: commit)
        field.draft.edit("12")
        let changedAt = clock.now
        let last = field.changed(commit: commit)
        await last.value

        #expect(writes.map(\.0) == [12])
        let writtenAt = try #require(writes.first?.1)
        #expect(changedAt.duration(to: writtenAt) >= .milliseconds(400))
        field.confirm(commit: commit)
        #expect(writes.count == 1)
    }

    @Test func cancelledTimerCannotCommitAfterItsWaitSucceeds() async throws {
        let field = SettingsNumberEdit(NumberInputDraft(value: 4))
        let (waits, sleeping) = AsyncStream<CheckedContinuation<Void, Never>>.makeStream()
        var waiter = waits.makeAsyncIterator()
        let editedAt = ContinuousClock().now
        var now = editedAt
        var writes: [(Decimal, ContinuousClock.Instant)] = []
        let commit: (Decimal) -> Void = { writes.append(($0, now)) }

        field.draft.edit("1")
        let first = field.changed(
            now: { now },
            sleepUntil: { deadline in
                #expect(deadline == editedAt.advanced(by: .milliseconds(400)))
                await withCheckedContinuation { sleeping.yield($0) }
            }, commit: commit)
        let expired = try #require(await waiter.next())

        now = editedAt.advanced(by: .milliseconds(425))
        let lastEditedAt = now
        field.draft.edit("12")
        let last = field.changed(
            now: { now },
            sleepUntil: { deadline in
                await first.value
                #expect(writes.isEmpty)
                #expect(field.draft.value == 4)
                #expect(deadline == lastEditedAt.advanced(by: .milliseconds(400)))
                now = deadline
            }, commit: commit)
        expired.resume()
        await last.value
        #expect(writes.map(\.0) == [12])
        #expect(writes.first?.1 == lastEditedAt.advanced(by: .milliseconds(400)))
    }

    @Test func timerUsesTheEditTimeEvenWhenItsTaskStartsLate() async {
        let field = SettingsNumberEdit(NumberInputDraft(value: 4))
        let editedAt = ContinuousClock().now
        var now = editedAt
        var writes: [Decimal] = []

        field.draft.edit("12")
        let task = field.changed(
            now: { now },
            sleepUntil: { deadline in
                #expect(deadline == editedAt.advanced(by: .milliseconds(400)))
                #expect(deadline <= now)
            }, commit: { writes.append($0) })
        now = editedAt.advanced(by: .milliseconds(450))
        await task.value
        #expect(writes == [12])
    }

    @Test func confirmationCommitsTheLatestDraftOnce() async throws {
        let field = SettingsNumberEdit(NumberInputDraft(value: 4))
        var writes: [Decimal] = []
        let commit: (Decimal) -> Void = { writes.append($0) }
        field.draft.edit("1")
        field.changed(commit: commit)
        field.draft.edit("12")
        field.changed(commit: commit)
        field.confirm(commit: commit)
        field.confirm(commit: commit)
        try await Task.sleep(for: .milliseconds(450))
        #expect(writes == [12])
        #expect(field.draft.text == "12")
    }

    @Test func checkingAnEmptyDraftDoesNotApplyItsDefault() {
        let field = SettingsNumberEdit(NumberInputDraft(value: 5, minimum: 1, maximum: 12, emptyValue: 1))
        var writes: [Decimal] = []
        let commit: (Decimal) -> Void = { writes.append($0) }
        field.draft.edit("")
        field.check(commit: commit)
        #expect(writes.isEmpty)
        #expect(field.draft.text == "")
        field.confirm(commit: commit)
        #expect(writes == [1])
    }

    @Test func onlyAnExternalValueChangeDiscardsAnEditedReading() {
        let field = SettingsNumberEdit(NumberInputDraft(value: 12, minimum: 0, maximum: 40))
        field.draft.edit("41")
        field.check { _ in Issue.record("Invalid input committed") }
        field.synchronize(with: 12)
        #expect(field.draft.text == "41")
        #expect(field.draft.error == .outOfRange(41))
        field.synchronize(with: 16)
        #expect(field.draft.text == "16")
        #expect(field.draft.error == nil)
    }

    @Test func aStepCommitsAtOnceAndStaysInRange() async throws {
        let field = SettingsNumberEdit(NumberInputDraft(value: 4, minimum: 1, maximum: 12))
        var writes: [Decimal] = []
        let commit: (Decimal) -> Void = { writes.append($0) }
        field.step(by: 1, commit: commit)
        #expect(writes == [5])
        field.draft.edit("12")
        field.changed(commit: commit)
        field.step(by: 1, commit: commit)
        field.step(by: 1, commit: commit)
        #expect(writes == [5, 12])
        try await Task.sleep(for: .milliseconds(450))
        #expect(writes == [5, 12])
    }

    @Test func startingACompositionOrOverwritingADraftCancelsThePendingWrite() async throws {
        let field = SettingsNumberEdit(NumberInputDraft(value: 12, minimum: 0, maximum: 40))
        var writes: [Decimal] = []
        let commit: (Decimal) -> Void = { writes.append($0) }
        field.draft.edit("20")
        field.changed(commit: commit)
        field.cancelPending()
        try await Task.sleep(for: .milliseconds(450))
        #expect(writes.isEmpty)
        #expect(field.draft.text == "20")
        field.changed(commit: commit)
        field.reset(to: 12)
        field.confirm(commit: commit)
        try await Task.sleep(for: .milliseconds(450))
        #expect(writes.isEmpty)
        #expect(field.draft.text == "12")
    }
}
