import CoreGraphics
import Testing

@testable import plonk

struct PinnedShotSourceTests {
    private let display = CGRect(x: -1200, y: 640, width: 1200, height: 900)
    private let pixels = CGSize(width: 2400, height: 1800)

    @Test func retinaSelectionMapsToItsOwnDisplaysCaptureAndWindowCoordinates() throws {
        let source = try #require(
            PinnedShotSource(
                displayID: 42, displayFrame: display, bitmapSize: pixels,
                pixelSelection: CGRect(x: 100, y: 80, width: 401, height: 240)))
        #expect(source.displayID == 42)
        #expect(source.rect == CGRect(x: 50, y: 40, width: 200.5, height: 120))
        #expect(source.originalFrame == CGRect(x: -1150, y: 1380, width: 200.5, height: 120))
    }

    @Test(arguments: [CGRect.zero, CGRect(x: 2300, y: 50, width: 150, height: 80)])
    func emptyAndOffDisplaySelectionsCannotStartCapture(_ selection: CGRect) {
        #expect(
            PinnedShotSource(
                displayID: 42, displayFrame: display, bitmapSize: pixels,
                pixelSelection: selection) == nil)
    }
}
