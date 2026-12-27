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
    let onEvent: (Event) -> Void

    var body: some View {
        Input(
            title: title, text: draft.text, width: width, unit: unit, error: error,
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

    private var error: LocalizedStringResource? {
        let integer = draft.precision == 0
        switch draft.error {
        case nil: return nil
        case .required: return integer ? .numberInputRequiredInteger : .numberInputRequiredNumber
        case .overflow: return integer ? .numberInputIntegerOverflow : .numberInputNumberOverflow
        case .outOfRange(let value):
            let attempted = reading(value)
            if let min = draft.minimum, let max = draft.maximum {
                let low = NSDecimalNumber(decimal: min).stringValue
                let high = reading(max)
                return integer
                    ? .numberInputIntegerRange(attempted, low, high)
                    : .numberInputNumberRange(attempted, low, high)
            }
            if let min = draft.minimum { return .numberInputMinimum(attempted, reading(min)) }
            if let max = draft.maximum { return .numberInputMaximum(attempted, reading(max)) }
            return nil
        }
    }

    private func reading(_ value: Decimal) -> String {
        let number = NSDecimalNumber(decimal: value).stringValue
        guard let unit else { return number }
        return String(localized: .numberInputWithUnit(number, String(localized: unit)))
    }
}
