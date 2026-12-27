import Foundation
import Testing

@testable import plonk

struct NumberInputDraftTests {
    @Test(arguments: ["12px", "-12", "+12", "1.2.3", " 12", "12\n", "1,2", "١٢", "１２．３", "1.5", "."])
    func rejectsTheWholeInvalidEdit(_ text: String) {
        var field = NumberInputDraft(value: 4)
        let edited = field.edit(text)
        #expect(!edited)
        #expect(field.text == "4")
        #expect(!field.isEdited)
    }

    @Test func confirmsFullWidthDigitsAndTruncatesBeforeCheckingBounds() {
        var field = NumberInputDraft(value: 0, precision: 2, maximum: Decimal(string: "1.23"))
        field.edit("００１.２３９")
        #expect(field.text == "001.239")
        let accepted = Decimal(string: "1.23")!
        #expect(field.validate(.confirmation) == .value(accepted))
        field.reset(to: accepted)
        #expect(field.text == "1.23")
        field.edit("1.249")
        #expect(field.validate(.editing) == .invalid(.outOfRange(Decimal(string: "1.24")!)))
        #expect(field.text == "1.249")
        field.edit(".560")
        #expect(field.error == nil)
        #expect(field.validate(.confirmation) == .value(Decimal(string: "0.56")!))
    }

    @Test func onlyConfirmationMayUseTheEmptyDefault() {
        var field = NumberInputDraft(value: 5, precision: 1, minimum: 1, maximum: 12, emptyValue: 1)
        field.edit("")
        #expect(field.validate(.editing) == .empty)
        #expect(field.validate(.confirmation) == .value(1))
        field.edit(".")
        #expect(field.validate(.confirmation) == .invalid(.required))
        field.edit(".9")
        #expect(field.validate(.confirmation) == .invalid(.outOfRange(Decimal(string: "0.9")!)))
        field.edit("13")
        #expect(field.validate(.confirmation) == .invalid(.outOfRange(13)))
        field.restore()
        #expect(field.text == "5")
        #expect(field.error == nil)
    }

    @Test func keepsTheOriginalFractionUntilAnEditIsConfirmed() {
        var field = NumberInputDraft(value: Decimal(string: "12.5")!)
        #expect(field.text == "12")
        let edited = field.edit("12")
        #expect(!edited)
        #expect(field.value == Decimal(string: "12.5")!)
        field.edit("")
        #expect(field.validate(.confirmation) == .invalid(.required))
        let fraction = field.edit("12.987")
        #expect(!fraction)
    }

    @Test func integerLimitsAreExactAndBoundariesMayBeOmitted() {
        var field = NumberInputDraft(value: 0)
        #expect(field.validate(.confirmation) == .value(0))
        field.edit("\(Int.max)")
        #expect(field.validate(.confirmation) == .value(Decimal(Int.max)))
        field.edit("\(Int.max)0")
        #expect(field.validate(.confirmation) == .invalid(.overflow))

        var minimum = NumberInputDraft(value: 5, minimum: 5)
        var maximum = NumberInputDraft(value: 5, maximum: 5)
        for (text, low, high) in [("4", false, true), ("5", true, true), ("6", true, false)] {
            _ = minimum.edit(text)
            _ = maximum.edit(text)
            let value = Decimal(string: text)!
            #expect(minimum.validate(.confirmation) == (low ? .value(value) : .invalid(.outOfRange(value))))
            #expect(maximum.validate(.confirmation) == (high ? .value(value) : .invalid(.outOfRange(value))))
        }
    }

    @Test func steppingStartsAtTheDraftEvenOutsideTheRange() {
        var field = NumberInputDraft(value: 16, minimum: 5, maximum: 9999)
        field.edit("2")
        #expect(field.step(by: 10) == .value(12))
        #expect(field.step(by: 1) == .value(13))
        field.edit("2")
        #expect(field.step(by: 1) == .value(5))
        field.edit("")
        #expect(field.step(by: -10) == .value(6))
        field.edit(String(Int.max))
        #expect(field.step(by: 1) == .value(9999))
    }
}
