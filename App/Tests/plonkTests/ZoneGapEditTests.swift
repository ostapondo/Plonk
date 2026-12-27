import Testing

@testable import plonk

struct ZoneGapEditTests {
    @Test func previewKeepsTheLastValidReadingUntilSaveOrEscape() {
        var gap = ZoneGapEdit(saved: 12)
        gap.field.edit("20")
        gap.updatePreview()
        #expect(gap.preview == 20)
        gap.field.edit("")
        gap.updatePreview()
        #expect(gap.preview == 20)
        gap.field.edit("41")
        gap.updatePreview()
        #expect(gap.preview == 20)
        #expect(gap.valueToSave() == nil)
        #expect(gap.field.error == .outOfRange(41))
        #expect(gap.field.text == "41")

        gap.field.restore()
        gap.restorePreview()
        #expect(gap.preview == 12)
        #expect(gap.field.text == "12")
        #expect(gap.field.error == nil)
    }

    @Test func savingUsesTheLatestEditAndKeepsAnUntouchedFraction() {
        var gap = ZoneGapEdit(saved: 12.5)
        #expect(gap.field.text == "12")
        #expect(gap.preview == 12.5)
        #expect(gap.valueToSave() == 12.5)
        gap.field.edit("")
        #expect(gap.valueToSave() == 0)
        gap.field.edit("12")
        #expect(gap.valueToSave() == 12)
        gap.field.edit("20")
        #expect(gap.valueToSave() == 20)
    }
}
