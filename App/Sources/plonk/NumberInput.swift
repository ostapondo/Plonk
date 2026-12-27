import SwiftUI

struct NumberInput: View {
    enum Event {
        case changed, compositionStarted, confirmed, blurred, cancelled
        case stepped(NumberInputDraft.Result)
    }

    let title: LocalizedStringResource
    @Binding var draft: NumberInputDraft
    var unit: LocalizedStringResource?
    var width: CGFloat = 56
    var allowsStepping = false
    /// Without a border until the pointer is on it, for a value in a row.
    var quiet = false
    /// Off where the row says what is wrong itself, with `draft.message`.
    var showsError = true
    let onEvent: (Event) -> Void

    var body: some View {
        Input(
            title: title, text: draft.text, width: width, unit: unit,
            error: showsError ? draft.message(unit: unit) : nil,
            quiet: quiet, revision: draft.revision, handlesVerticalArrows: allowsStepping,
            normalize: NumberInputDraft.normalized,
            onEvent: handle
        ) {
            if let unit {
                Text(unit).font(.system(size: 12, design: .monospaced)).foregroundStyle(Ink.text)
            }
        }
    }

    private func handle(_ event: InputField.Event) {
        switch event {
        case .changed(let text):
            if draft.edit(text) { onEvent(.changed) }
        case .compositionStarted: onEvent(.compositionStarted)
        case .confirmed: onEvent(.confirmed)
        case .blurred: onEvent(.blurred)
        case .cancelled:
            draft.restore()
            onEvent(.cancelled)
        case .stepped(let amount):
            let result = draft.step(by: amount)
            onEvent(.stepped(result))
        }
    }
}

/// What is wrong with a number, for a row that keeps it off the field's line.
struct NumberInputMessage: View {
    let draft: NumberInputDraft
    var unit: LocalizedStringResource?

    var body: some View {
        if let message = draft.message(unit: unit) {
            Text(message)
                .font(.system(size: 12))
                .foregroundStyle(Ink.error)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

extension NumberInputDraft {
    /// Why the draft cannot be taken, in words, or nil when it can.
    func message(unit: LocalizedStringResource?) -> LocalizedStringResource? {
        let integer = precision == 0
        switch error {
        case nil: return nil
        case .required: return integer ? .numberInputRequiredInteger : .numberInputRequiredNumber
        case .overflow: return integer ? .numberInputIntegerOverflow : .numberInputNumberOverflow
        case .outOfRange(let value):
            let attempted = reading(value, unit)
            if let min = minimum, let max = maximum {
                let low = NSDecimalNumber(decimal: min).stringValue
                let high = reading(max, unit)
                return integer
                    ? .numberInputIntegerRange(attempted, low, high)
                    : .numberInputNumberRange(attempted, low, high)
            }
            if let min = minimum { return .numberInputMinimum(attempted, reading(min, unit)) }
            if let max = maximum { return .numberInputMaximum(attempted, reading(max, unit)) }
            return nil
        }
    }

    private func reading(_ value: Decimal, _ unit: LocalizedStringResource?) -> String {
        let number = NSDecimalNumber(decimal: value).stringValue
        guard let unit else { return number }
        return String(localized: .numberInputReading(number, String(localized: unit)))
    }
}
