import AppKit
import Testing
@testable import plonk

@MainActor
struct PinnedShotControlsTests {
    @Test func hoverControlsMatchTheWindowLayout() throws {
        _ = NSApplication.shared
        let controls = PinnedShotControls(close: {}, unpin: {})
        controls.arrange(in: CGRect(x: 0, y: 0, width: 183, height: 163),
                         detached: false, percent: 100)

        #expect(controls.subviews.count == 3)
        let buttons = controls.subviews.compactMap { $0 as? QuickShotButton }
        let close = try #require(buttons.first)
        let unpin = try #require(buttons.dropFirst().first)
        #expect(close.frame == CGRect(x: 10, y: 121, width: 32, height: 32))
        #expect(unpin.frame == CGRect(x: 141, y: 121, width: 32, height: 32))
        #expect(close.layer?.cornerRadius == 16)
        #expect(unpin.layer?.cornerRadius == 16)
        #expect(close.image?.size == CGSize(width: 26, height: 26))
        #expect(unpin.image?.size == CGSize(width: 26, height: 26))
        #expect(close.image?.isTemplate == true)
        #expect(unpin.image?.isTemplate == true)
        #expect(close.contentTintColor == NSColor(srgbRed: 1, green: 74 / 255, blue: 77 / 255, alpha: 1))
        #expect(unpin.contentTintColor == NSColor(srgbRed: 0, green: 142 / 255, blue: 247 / 255, alpha: 1))
        #expect(PinnedShotIcons.close?.size == CGSize(width: 24, height: 24))
        #expect(PinnedShotIcons.pin?.size == CGSize(width: 24, height: 24))
        #expect(!unpin.isHidden)

        let badge = try #require(controls.subviews.last)
        #expect(badge.frame == CGRect(x: 65.5, y: 10, width: 52, height: 22))
        #expect(badge.subviews.count == 1)
        let scale = try #require(badge.subviews.first as? NSTextField)
        #expect(scale.stringValue == PinnedShotControls.percentage(100))
        #expect(scale.font?.pointSize == 14)
    }

    @Test func controlsFitAtTheMinimumHoverSize() throws {
        _ = NSApplication.shared
        let controls = PinnedShotControls(close: {}, unpin: {})
        controls.arrange(in: CGRect(x: 0, y: 0, width: 70, height: 70),
                         detached: false, percent: 100)

        let close = try #require(controls.subviews.first)
        let unpin = try #require(controls.subviews.dropFirst().first)
        let badge = try #require(controls.subviews.last)
        #expect(close.frame == CGRect(x: 2, y: 34, width: 32, height: 32))
        #expect(unpin.frame == CGRect(x: 36, y: 34, width: 32, height: 32))
        #expect(badge.frame == CGRect(x: 10.5, y: 10, width: 48, height: 18))
        #expect(close.frame.minY - badge.frame.maxY == 6)
    }

    @Test func detachedControlsFitInOneRow() throws {
        _ = NSApplication.shared
        let controls = PinnedShotControls(close: {}, unpin: {})
        controls.arrange(in: CGRect(origin: .zero, size: PinnedShotControls.rowSize),
                         detached: true, percent: 150)

        let close = try #require(controls.subviews.first)
        let unpin = try #require(controls.subviews.dropFirst().first)
        let badge = try #require(controls.subviews.last)
        #expect(close.frame.size == CGSize(width: 32, height: 32))
        #expect(unpin.frame.size == CGSize(width: 32, height: 32))
        #expect(close.frame.minY >= 4)
        #expect(close.frame.maxX < badge.frame.minX && badge.frame.maxX < unpin.frame.minX)
        for view in controls.subviews {
            #expect(view.frame.midY == controls.bounds.midY)
            #expect(controls.bounds.contains(view.frame))
        }
    }
}
