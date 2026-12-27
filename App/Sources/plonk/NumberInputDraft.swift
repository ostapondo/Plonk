import Foundation

struct NumberInputDraft {
    enum Check { case editing, confirmation }
    enum ValidationError: Equatable {
        case required, overflow
        case outOfRange(Decimal)
    }
    enum Result: Equatable {
        case value(Decimal)
        case empty
        case invalid(ValidationError)
    }

    let precision: Int
    let minimum: Decimal?
    let maximum: Decimal?
    let emptyValue: Decimal?
    private(set) var value: Decimal
    private(set) var text: String
    private(set) var isEdited = false
    private(set) var error: ValidationError?
    private(set) var revision = 0

    init(
        value: Decimal, precision: Int = 0, minimum: Decimal? = nil,
        maximum: Decimal? = nil, emptyValue: Decimal? = nil
    ) {
        precondition(precision >= 0)
        if let minimum, let maximum { precondition(minimum <= maximum) }
        self.precision = precision
        self.minimum = minimum
        self.maximum = maximum
        self.emptyValue = emptyValue
        self.value = value
        text = Self.display(value, precision: precision)
    }

    static func normalized(_ text: String) -> String? {
        var normalized = String.UnicodeScalarView()
        var hasPoint = false
        for scalar in text.unicodeScalars {
            switch scalar.value {
            case 48...57: normalized.append(scalar)
            case 0xFF10...0xFF19: normalized.append(Unicode.Scalar(scalar.value - 0xFF10 + 48)!)
            case 46 where !hasPoint:
                hasPoint = true
                normalized.append(scalar)
            default: return nil
            }
        }
        return String(normalized)
    }

    @discardableResult
    mutating func edit(_ proposed: String) -> Bool {
        guard let accepted = Self.normalized(proposed), text != accepted,
            precision > 0 || !accepted.contains(".")
        else { return false }
        text = accepted
        isEdited = true
        error = nil
        return true
    }

    mutating func validate(_ check: Check) -> Result {
        let result: Result
        if text.isEmpty {
            if check == .editing {
                result = .empty
            } else if let emptyValue {
                result = checkedBounds(Self.truncated(emptyValue, precision: precision))
            } else {
                result = .invalid(.required)
            }
        } else if text == "." {
            result = .invalid(.required)
        } else if let number = parsed() {
            result = checkedBounds(number)
        } else {
            result = .invalid(.overflow)
        }
        if case .invalid(let reason) = result { error = reason } else { error = nil }
        return result
    }

    mutating func step(by amount: Int) -> Result {
        var next = Self.truncated(parsed() ?? value, precision: precision) + Decimal(amount)
        next = max(next, minimum ?? 0)
        if let maximum { next = min(next, maximum) }
        if precision == 0 { next = min(next, Decimal(Int.max)) }
        _ = edit(Self.display(next, precision: precision))
        return validate(.confirmation)
    }

    mutating func reset(to value: Decimal) {
        self.value = value
        restore()
    }

    mutating func restore() {
        format(value)
        isEdited = false
    }

    mutating func format(_ value: Decimal) {
        revision += 1
        text = Self.display(value, precision: precision)
        error = nil
    }

    private func parsed() -> Decimal? {
        guard !text.isEmpty, text != "." else { return nil }
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        let whole = parts[0].drop { $0 == "0" }
        let digits = whole.isEmpty ? "0" : String(whole)
        if precision == 0 { return Int(digits).map { Decimal($0) } }

        var fraction = parts.count == 2 ? parts[1].prefix(precision) : ""
        while fraction.last == "0" { fraction = fraction.dropLast() }
        let canonical = fraction.isEmpty ? digits : digits + "." + fraction
        guard let number = Decimal(string: canonical, locale: Locale(identifier: "en_US_POSIX")),
            NSDecimalNumber(decimal: number).stringValue == canonical
        else { return nil }
        return number
    }

    private func checkedBounds(_ number: Decimal) -> Result {
        guard precision != 0 || (number >= Decimal(Int.min) && number <= Decimal(Int.max)) else {
            return .invalid(.overflow)
        }
        if let minimum, number < minimum { return .invalid(.outOfRange(number)) }
        if let maximum, number > maximum { return .invalid(.outOfRange(number)) }
        return .value(number)
    }

    private static func truncated(_ value: Decimal, precision: Int) -> Decimal {
        var source = value
        var result = Decimal()
        NSDecimalRound(&result, &source, precision, value < 0 ? .up : .down)
        return result
    }

    private static func display(_ value: Decimal, precision: Int) -> String {
        NSDecimalNumber(decimal: truncated(value, precision: precision)).stringValue
    }
}
