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

    @Test func focusedControlsStepAndCommitTheSameReading() async throws {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 420, height: 100), styleMask: [.titled],
                              backing: .buffered, defer: false)
        var writes: [Double] = []
        let host = NSHostingView(rootView: MeasureRow(title: .mouseOpacity, range: 0.1...1, unit: .percent,
                                                      value: 0.85) { writes.append($0) })
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        let field = try #require(find(InputField.self, in: host))
        let slider = try #require(find(MeasureSlider.Control.self, in: host))
        defer { window.makeFirstResponder(nil) }

        func press(_ key: UInt16, _ characters: String, shift: Bool = false) throws {
            let event = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero,
                                                     modifierFlags: shift ? [.shift, .numericPad] : [.numericPad],
                                                     timestamp: 0, windowNumber: window.windowNumber, context: nil,
                                                     characters: characters, charactersIgnoringModifiers: characters,
                                                     isARepeat: false, keyCode: key))
            window.sendEvent(event)
        }

        field.selectText(nil)
        let editor = try #require(field.currentEditor() as? NSTextView)
        #expect(window.firstResponder === editor)
        editor.insertText("89", replacementRange: editor.selectedRange())
        try press(126, "\u{F700}")
        try press(126, "\u{F700}", shift: true)
        try press(126, "\u{F700}", shift: true)
        try press(125, "\u{F701}")
        try press(125, "\u{F701}", shift: true)
        #expect(writes == [0.90, 1, 0.99, 0.89])
        try await Task.sleep(for: .milliseconds(30))
        host.layoutSubtreeIfNeeded()
        #expect(slider.integerValue == 89)
        #expect(editor.string == "89")

        editor.setSelectedRange(NSRange(location: 1, length: 0))
        try press(123, "\u{F702}", shift: true)
        #expect(editor.selectedRange() == NSRange(location: 0, length: 1))

        #expect(window.makeFirstResponder(slider))
        #expect(window.firstResponder === slider)
        try press(126, "\u{F700}")
        try press(124, "\u{F703}", shift: true)
        try press(126, "\u{F700}", shift: true)
        try press(123, "\u{F702}")
        try press(125, "\u{F701}", shift: true)
        #expect(writes == [0.90, 1, 0.99, 0.89, 0.90, 1, 0.99, 0.89])
        try await Task.sleep(for: .milliseconds(400))
        host.layoutSubtreeIfNeeded()
        #expect(field.stringValue == "89")
        #expect(writes.count == 8)
    }

    private func find<T: NSView>(_ type: T.Type, in view: NSView) -> T? {
        if let match = view as? T { return match }
        for child in view.subviews {
            if let match = find(type, in: child) { return match }
        }
        return nil
    }
}
