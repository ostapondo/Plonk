import Foundation

extension LocalizedStringResource {
    static let numberInputRequiredInteger = Self.key("numberInput.requiredInteger")
    static let numberInputRequiredNumber = Self.key("numberInput.requiredNumber")
    static let numberInputIntegerOverflow = Self.key("numberInput.integerOverflow")
    static let numberInputNumberOverflow = Self.key("numberInput.numberOverflow")

    static func numberInputIntegerRange(_ value: String, _ minimum: String, _ maximum: String) -> Self {
        Self.key("numberInput.integerRange \(value) \(minimum) \(maximum)")
    }

    static func numberInputNumberRange(_ value: String, _ minimum: String, _ maximum: String) -> Self {
        Self.key("numberInput.numberRange \(value) \(minimum) \(maximum)")
    }

    static func numberInputMinimum(_ value: String, _ minimum: String) -> Self {
        Self.key("numberInput.minimum \(value) \(minimum)")
    }

    static func numberInputMaximum(_ value: String, _ maximum: String) -> Self {
        Self.key("numberInput.maximum \(value) \(maximum)")
    }

    static func numberInputWithUnit(_ value: String, _ unit: String) -> Self {
        Self.key("numberInput.withUnit \(value) \(unit)")
    }
}
