import AppKit
import Testing

@testable import plonk

@MainActor
struct ShotTextToolTests {

    @Test func textToolHasAnSVGAndSystemSymbolFallback() {
        #expect(NSImage(systemSymbolName: Annotation.Kind.text.symbol, accessibilityDescription: nil) != nil)
        #expect(ShotIcons.annotations[.text]?.size == CGSize(width: 24, height: 24))
        #expect(!Annotation.Kind.text.acceptsAPIPoints)
    }

    @Test(arguments: ["8", "144", "145", "7", "", "8.5", "１４４"])
    func fontSizeAcceptsOnlyWholeNumbersInRange(_ draft: String) {
        let range = Annotation.Kind.text.widthRange
        var field = NumberInputDraft(value: 24, minimum: Decimal(range.lowerBound), maximum: Decimal(range.upperBound))
        var accepted: Decimal?
        if field.edit(draft), case .value(let value) = field.validate(.confirmation) { accepted = value }
        #expect(accepted == ["8": 8, "144": 144, "１４４": 144][draft])
    }
}
