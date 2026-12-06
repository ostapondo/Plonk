import AppKit
import Testing
@testable import plonk

@MainActor
struct PinnedShotPanelTests {
    @Test func pinchUsesTheStartingPointerAndAccumulatesInBothDirections() throws {
        _ = NSApplication.shared
        let area = try #require(NSScreen.main?.visibleFrame)
        let frame = CGRect(x: area.midX - 100, y: area.midY - 75, width: 200, height: 150)
        let panel = PinnedShotPanel(placement: .init(frame: frame, percent: 100),
                                    originalSize: frame.size, mode: .still)
        defer { panel.close() }
        let pointer = CGPoint(x: frame.minX + 50, y: frame.minY + 90)
        let outside = CGPoint(x: frame.maxX + 30, y: frame.maxY + 30)

        panel.magnifyPreview(0.05, phase: .began, at: pointer)
        #expect(panel.percent == 100)
        panel.magnifyPreview(0.06, phase: .changed, at: outside)
        #expect(panel.percent == 110)
        #expect(panel.frame.minX == frame.minX - 5 && panel.frame.minY == frame.minY - 9)
        panel.magnifyPreview(0, phase: .ended, at: outside)

        panel.magnifyPreview(-0.2, phase: .began, at: outside)
        #expect(panel.percent == 110)
        panel.magnifyPreview(-0.06, phase: .began, at: pointer)
        panel.magnifyPreview(-0.05, phase: .ended, at: pointer)
        #expect(panel.percent == 100)
    }
}
