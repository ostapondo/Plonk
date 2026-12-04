import SwiftUI
import Testing
@testable import plonk

@MainActor
struct MeasureRowTests {
    @Test func displayedUnitsRoundTripToConfigurationValues() {
        #expect(MeasureRow.Unit.milliseconds.reading(0.35) == 350)
        #expect(MeasureRow.Unit.milliseconds.stored(350) == 0.35)
        #expect(MeasureRow.Unit.percent.reading(0.75) == 75)
        #expect(MeasureRow.Unit.percent.stored(75) == 0.75)
        #expect(MeasureRow.Unit.plain.reading(31) == 31)
        #expect(MeasureRow.Unit.plain.suffix == nil)
    }

    @Test func sliderTakeoverCancelsTheTextWriteAndCommitsOnlyAChangedReading() async throws {
        let edit = SettingsNumberEdit(NumberInputDraft(value: 12, minimum: 0, maximum: 40))
        var writes: [Decimal] = []
        let commit: (Decimal) -> Void = { writes.append($0) }
        edit.draft.edit("20")
        edit.changed(commit: commit)
        edit.discardTextEdit()
        edit.confirm(commit: commit)
        edit.beginSliderTracking()
        edit.previewSliderReading(14)
        try await Task.sleep(for: .milliseconds(450))
        #expect(edit.draft.text == "14")
        #expect(writes.isEmpty)
        edit.endSliderTracking(16, commit: commit)
        #expect(writes == [16])

        edit.draft.edit("41")
        edit.check(commit: commit)
        #expect(edit.draft.error == .outOfRange(41))
        edit.beginSliderTracking()
        #expect(edit.draft.error == nil)
        edit.previewSliderReading(18)
        edit.endSliderTracking(16, commit: commit)
        #expect(writes == [16])
    }

    @Test func hostedRowSynchronizesItsTextFieldAndSlider() async throws {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 420, height: 100), styleMask: [.titled],
                              backing: .buffered, defer: false)
        var writes: [Double] = []
        let host = NSHostingView(rootView: MeasureRow(title: .zonesGap, range: 0...40, value: 12) { writes.append($0) })
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        let field = try #require(find(InputField.self, in: host))
        let slider = try #require(find(MeasureSlider.Control.self, in: host))
        defer { window.makeFirstResponder(nil) }
        field.selectText(nil)
        let editor = try #require(field.currentEditor() as? NSTextView)
        editor.insertText("19", replacementRange: editor.selectedRange())
        editor.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        #expect(writes == [19])
        try await Task.sleep(for: .milliseconds(30))
        host.layoutSubtreeIfNeeded()
        #expect(slider.integerValue == 19)

        slider.integerValue = 21
        slider.sendAction(slider.action, to: slider.target)
        #expect(writes == [19, 21])
        try await Task.sleep(for: .milliseconds(30))
        host.layoutSubtreeIfNeeded()
        #expect(editor.string == "21")
    }

    private func find<T: NSView>(_ type: T.Type, in view: NSView) -> T? {
        if let match = view as? T { return match }
        for child in view.subviews {
            if let match = find(type, in: child) { return match }
        }
        return nil
    }
}
