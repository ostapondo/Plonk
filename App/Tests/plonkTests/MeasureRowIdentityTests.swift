import AppKit
import SwiftUI
import Testing

@testable import plonk

/// A number that is out of range puts a line of text under its row. The field
/// it is being typed into has to be the same one before, during and after.
@MainActor
struct MeasureRowIdentityTests {
    private final class Setting: ObservableObject {
        @Published var gap: Double = 12
        var saved: [Double] = []
    }

    private struct Host: View {
        @ObservedObject var setting: Setting

        var body: some View {
            SettingsSection(title: .zonesWindows) {
                MeasureRow(title: .zonesGap, help: .zonesGapHelp, range: 0...Config.gapLimit, value: setting.gap) {
                    setting.gap = $0
                    setting.saved.append($0)
                }
            }
        }
    }

    @Test(arguments: [233.0, 300, 360, 760])
    func theFieldSurvivesAWrongNumberAndItsCorrection(width: Double) async throws {
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: width, height: 200), styleMask: [.titled], backing: .buffered,
            defer: false)
        window.isReleasedWhenClosed = false
        let setting = Setting()
        let host = NSHostingView(rootView: Host(setting: setting))
        window.contentView = host
        defer { window.makeFirstResponder(nil) }
        // A busy CI machine can take seconds to draw what was typed, so wait for
        // the row to get there and only then for it to stay there.
        func settle(until arrived: () -> Bool = { true }) async throws {
            let deadline = ContinuousClock.now + .seconds(20)
            repeat {
                host.layoutSubtreeIfNeeded()
                try await Task.sleep(for: .milliseconds(150))
            } while !arrived() && ContinuousClock.now < deadline
            for _ in 0..<2 {
                host.layoutSubtreeIfNeeded()
                try await Task.sleep(for: .milliseconds(150))
            }
        }
        try await settle()
        let height = host.fittingSize.height
        let field = try #require(find(InputField.self, in: host).first)
        window.makeFirstResponder(field)
        let editor = try #require(field.currentEditor() as? NSTextView)

        for digit in ["9", "9", "9"] { editor.insertText(digit, replacementRange: editor.selectedRange()) }
        try await settle { host.fittingSize.height > height }
        #expect(host.fittingSize.height > height)
        #expect(find(InputField.self, in: host) == [field])
        #expect(field.currentEditor() === editor)

        editor.selectAll(nil)
        editor.insertText("2", replacementRange: editor.selectedRange())
        host.layoutSubtreeIfNeeded()
        editor.insertText("0", replacementRange: editor.selectedRange())
        try await settle { host.fittingSize.height == height && setting.saved == [20] }
        #expect(host.fittingSize.height == height)
        #expect(find(InputField.self, in: host) == [field])
        #expect(field.currentEditor() === editor)
        #expect(setting.saved == [20])
    }

    /// The slider gives up its width before the title gives up its line.
    @Test func theSliderIsShorterInANarrowColumn() async throws {
        for (width, expected) in [(180.0, 44.0...80), (363, 110...110)] {
            let host = NSHostingView(rootView: Host(setting: Setting()))
            host.frame = CGRect(x: 0, y: 0, width: width, height: 200)
            host.layoutSubtreeIfNeeded()
            let slider = try #require(find(MeasureSlider.Control.self, in: host).first)
            // SwiftUI sizes the alignment rect; macOS 15 draws the frame wider than that.
            let laidOut = slider.alignmentRect(forFrame: slider.frame).width
            #expect(expected.contains(laidOut.rounded()))
        }
    }

    @Test func aPercentSignStandsAgainstItsNumber() {
        #expect(String(localized: .numberInputReading("100", String(localized: .commonPercent))) == "100%")
        #expect(String(localized: .numberInputReading("12", String(localized: .commonPoints))) == "12 pt")
    }

    @Test func aNumberAndItsUnitStandBetweenMinusAndPlus() {
        // 14 of digits and 18 of unit in 56 leave 12 on either side.
        #expect(AnnotationStyleSettingRow.fieldWidth(digits: 14, after: 18, in: 56) == 26)
        #expect(AnnotationStyleSettingRow.fieldWidth(digits: 60, after: 18, in: 56) == 38)
    }

    private func find<T: NSView>(_ type: T.Type, in view: NSView) -> [T] {
        (view as? T).map { [$0] } ?? view.subviews.flatMap { find(type, in: $0) }
    }
}
