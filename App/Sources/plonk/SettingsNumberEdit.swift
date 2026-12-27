import Combine
import Foundation

@MainActor
final class SettingsNumberEdit: ObservableObject {
    @Published var draft: NumberInputDraft
    private var pending: Task<Void, Never>?
    private var sliderStart: Decimal?

    init(_ draft: NumberInputDraft) { self.draft = draft }

    deinit { pending?.cancel() }

    @discardableResult
    func changed(
        now: () -> ContinuousClock.Instant = { ContinuousClock().now },
        sleepUntil: @escaping @MainActor (ContinuousClock.Instant) async throws -> Void = {
            try await ContinuousClock().sleep(until: $0)
        },
        commit: @escaping (Decimal) -> Void
    ) -> Task<Void, Never> {
        let deadline = now().advanced(by: .milliseconds(400))
        cancelPending()
        let task = Task { [weak self] in
            do { try await sleepUntil(deadline) } catch { return }
            guard !Task.isCancelled else { return }
            self?.check(commit: commit)
        }
        pending = task
        return task
    }

    func cancelPending() {
        pending?.cancel()
        pending = nil
    }

    func check(commit: (Decimal) -> Void) { settle(.editing, commit: commit) }

    func confirm(commit: (Decimal) -> Void) { settle(.confirmation, commit: commit) }

    func reset(to value: Decimal) {
        cancelPending()
        draft.reset(to: value)
    }

    func synchronize(with value: Decimal) {
        if sliderStart != nil {
            sliderStart = value
        } else if value != draft.value {
            reset(to: value)
        }
    }

    func beginSliderTracking() {
        sliderStart = draft.value
        discardTextEdit()
    }

    func discardTextEdit() {
        reset(to: draft.value)
    }

    func previewSliderReading(_ reading: Decimal) { draft.reset(to: reading) }

    func endSliderTracking(_ reading: Decimal, commit: (Decimal) -> Void) {
        let changed = reading != (sliderStart ?? draft.value)
        sliderStart = nil
        reset(to: reading)
        if changed { commit(reading) }
    }

    func accept(_ value: Decimal, commit: (Decimal) -> Void) {
        let changed = value != draft.value
        reset(to: value)
        if changed { commit(value) }
    }

    /// One press of a minus or plus button.
    func step(by amount: Int, commit: (Decimal) -> Void) { settle(draft.step(by: amount), commit: commit) }

    /// Takes what a step came to. A step commits at once, so a write still
    /// waiting on typing is dropped.
    func settle(_ result: NumberInputDraft.Result, commit: (Decimal) -> Void) {
        cancelPending()
        if case .value(let value) = result { accept(value, commit: commit) }
    }

    private func settle(_ check: NumberInputDraft.Check, commit: (Decimal) -> Void) {
        cancelPending()
        guard draft.isEdited, case .value(let value) = draft.validate(check) else { return }
        accept(value, commit: commit)
    }
}
