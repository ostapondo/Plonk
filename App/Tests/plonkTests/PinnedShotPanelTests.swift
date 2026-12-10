import AppKit
import Testing
@testable import plonk

@MainActor
struct PinnedShotPanelTests {
    @Test func pinStaysVisibleOnEverySpace() {
        _ = NSApplication.shared
        let frame = CGRect(x: 100, y: 100, width: 200, height: 150)
        let panel = PinnedShotPanel(placement: .init(frame: frame, percent: 100),
                                    originalSize: frame.size, mode: .still)
        defer { panel.close() }
        #expect(panel.collectionBehavior.contains(.canJoinAllSpaces))
        #expect(panel.collectionBehavior.contains(.fullScreenAuxiliary))
    }

    @Test func pinchUsesTheStartingPointerAndAccumulatesInBothDirections() throws {
        _ = NSApplication.shared
        let area = try #require(NSScreen.main?.visibleFrame)
        let frame = CGRect(x: area.midX - 100, y: area.midY - 75, width: 200, height: 150)
        let panel = PinnedShotPanel(placement: .init(frame: frame, percent: 100),
                                    originalSize: frame.size, mode: .still)
        defer { panel.close() }
        let initialFrame = panel.frame
        let pointer = CGPoint(x: initialFrame.minX + 50, y: initialFrame.minY + 90)
        let outside = CGPoint(x: initialFrame.maxX + 30, y: initialFrame.maxY + 30)

        panel.magnifyPreview(0.05, phase: .began, at: pointer)
        #expect(panel.percent == 100)
        panel.magnifyPreview(0.06, phase: .changed, at: outside)
        #expect(panel.percent == 110)
        // AppKit can round the window origin when applying a frame.
        #expect(abs(panel.frame.minX - (initialFrame.minX - 5)) <= 1)
        #expect(abs(panel.frame.minY - (initialFrame.minY - 9)) <= 1)
        panel.magnifyPreview(0, phase: .ended, at: outside)

        panel.magnifyPreview(-0.2, phase: .began, at: outside)
        #expect(panel.percent == 110)
        panel.magnifyPreview(-0.06, phase: .began, at: pointer)
        panel.magnifyPreview(-0.05, phase: .ended, at: pointer)
        #expect(panel.percent == 100)
    }
}
