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

    /// A number as it is read: "12 pt", and "100%" where the language writes
    /// the percent sign without a space.
    static func numberInputReading(_ value: String, _ unit: String) -> Self {
        unit == String(localized: .commonPercent)
            ? numberInputWithPercent(value) : Self.key("numberInput.withUnit \(value) \(unit)")
    }

    private static func numberInputWithPercent(_ value: String) -> Self {
        Self.key("numberInput.withPercent \(value)")
    }
}
