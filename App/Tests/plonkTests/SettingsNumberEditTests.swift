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
        try await Task.sleep(for: .milliseconds(150))
        field.draft.edit("12")
        let changedAt = clock.now
        field.changed(commit: commit)
        try await Task.sleep(for: .milliseconds(480))

        #expect(writes.map(\.0) == [12])
        let writtenAt = try #require(writes.first?.1)
        #expect(changedAt.duration(to: writtenAt) >= .milliseconds(400))
        field.confirm(commit: commit)
        #expect(writes.count == 1)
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
