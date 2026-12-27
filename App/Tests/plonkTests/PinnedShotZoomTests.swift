import CoreGraphics
import Testing

@testable import plonk

struct PinnedShotZoomTests {
    @Test func continuousInputAccumulatesUntilTheNextStep() {
        var zoom = PinnedShotZoom()
        #expect(zoom.apply(4, at: 100, limits: 30...200) == 100)
        #expect(zoom.apply(5, at: 100, limits: 30...200) == 100)
        #expect(zoom.apply(1, at: 100, limits: 30...200) == 110)
        #expect(zoom.apply(-10, at: 110, limits: 30...200) == 100)
    }

    @Test(arguments: [50, 150])
    func continuousInputStopsAtOriginalSizeBeforeCrossing(_ startingPercent: Int) {
        var zoom = PinnedShotZoom()
        let direction: CGFloat = startingPercent < 100 ? 1 : -1
        #expect(zoom.apply(65 * direction, at: startingPercent, limits: 30...200) == 100)
        #expect(zoom.apply(5 * direction, at: 100, limits: 30...200) == 100)
        #expect(zoom.apply(5 * direction, at: 100, limits: 30...200) == 100 + Int(direction) * 10)
    }

    @Test func excessInputAtTheLimitDoesNotDelayReversing() {
        var zoom = PinnedShotZoom()
        #expect(zoom.apply(-55, at: 50, limits: 30...200) == 30)
        #expect(zoom.apply(10, at: 30, limits: 30...200) == 40)
    }
}
