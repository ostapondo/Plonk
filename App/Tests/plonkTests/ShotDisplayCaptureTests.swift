import AppKit
import ScreenCaptureKit
import Testing
@testable import plonk

struct ShotDisplayCaptureTests {
    @Test func scrollingStreamLocksItsPointRegionAndPixelDimensions() {
        let source = CGRect(x: 32.5, y: 40, width: 256.5, height: 120)
        let configuration = ScrollShotCapture.configuration(source: source, pixels: CGSize(width: 513, height: 240))
        #expect(configuration.sourceRect == source)
        #expect(configuration.width == 513)
        #expect(configuration.height == 240)
        #expect(!configuration.showsCursor)
    }

    @Test func onlyNativeWindowPickerNeedsPlonkWindowsHidden() {
        #expect(!CaptureMode.region.quickShotNeedsHiddenWindows)
        #expect(CaptureMode.window.quickShotNeedsHiddenWindows)
        #expect(!CaptureMode.screen.quickShotNeedsHiddenWindows)
    }

    @Test(arguments: [1, 2])
    func requestsBackingPixelsWithoutThePointer(_ scale: Int) {
        let configuration = ShotDisplayCapture.configuration(
            displaySize: CGSize(width: 1440, height: 900), scale: CGFloat(scale)
        )

        #expect(configuration.width == 1440 * scale)
        #expect(configuration.height == 900 * scale)
        #expect(!configuration.showsCursor)
    }

    @Test func onlyGeneratedFramesCanSupplyTheInitialImage() {
        #expect(ScreenStreamFrame.hasImage(.started))
        #expect(ScreenStreamFrame.hasImage(.complete))
        #expect(!ScreenStreamFrame.hasImage(.idle))
        #expect(!ScreenStreamFrame.hasImage(.blank))
        #expect(!ScreenStreamFrame.hasImage(.suspended))
        #expect(!ScreenStreamFrame.hasImage(.stopped))
        #expect(!ScreenStreamFrame.hasImage(nil))
    }
}
