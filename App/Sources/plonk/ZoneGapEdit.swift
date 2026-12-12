import Foundation

struct ZoneGapEdit {
    private let original: Double
    var field: NumberInputDraft
    private(set) var preview: Double

    init(saved: Double) {
        original = saved
        preview = saved
        let reading = Decimal(string: String(saved), locale: Locale(identifier: "en_US_POSIX")) ?? Decimal(saved)
        field = NumberInputDraft(value: reading, minimum: 0,
                                 maximum: Decimal(Config.gapLimit), emptyValue: 0)
    }

    mutating func updatePreview(_ check: NumberInputDraft.Check = .editing) {
        guard field.isEdited, case .value(let value) = field.validate(check) else { return }
        preview = NSDecimalNumber(decimal: value).doubleValue
        if check == .confirmation { field.format(value) }
    }

    mutating func restorePreview() { preview = original }

    mutating func valueToSave() -> Double? {
        guard field.isEdited else { return original }
        guard case .value(let value) = field.validate(.confirmation) else { return nil }
        return NSDecimalNumber(decimal: value).doubleValue
    }
}
