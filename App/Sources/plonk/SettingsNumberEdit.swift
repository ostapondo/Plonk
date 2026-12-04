import Combine
import Foundation

@MainActor
final class SettingsNumberEdit: ObservableObject {
    @Published var draft: NumberInputDraft
    private var pending: Task<Void, Never>?
    private var sliderStart: Decimal?

    init(_ draft: NumberInputDraft) { self.draft = draft }

    deinit { pending?.cancel() }

    func changed(commit: @escaping (Decimal) -> Void) {
        cancelPending()
        pending = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(400)) } catch { return }
            self?.check(commit: commit)
        }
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

    private func settle(_ check: NumberInputDraft.Check, commit: (Decimal) -> Void) {
        cancelPending()
        guard draft.isEdited, case .value(let value) = draft.validate(check) else { return }
        accept(value, commit: commit)
    }
}
