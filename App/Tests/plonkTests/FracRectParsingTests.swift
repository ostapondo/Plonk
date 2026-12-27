import Foundation
import Testing

@testable import plonk

struct FracRectParsingTests {

    @Test func parsesAFrameInRange() throws {
        let frac = try #require(FracRect.parse(["x": 0.5, "y": 0, "w": 0.5, "h": 1]))
        #expect(abs(frac.x - 0.5) < 0.001)
        #expect(abs(frac.w - 0.5) < 0.001)
    }

    @Test func rejectsAFrameReachingPastTheScreen() {
        #expect(FracRect.parse(["x": 0.6, "y": 0, "w": 0.5, "h": 1]) == nil)
        #expect(FracRect.parse(["x": 0, "y": 0, "w": 2, "h": 1]) == nil)
    }

    @Test func rejectsNegativeOriginAndEmptySize() {
        #expect(FracRect.parse(["x": -0.1, "y": 0, "w": 0.5, "h": 1]) == nil)
        #expect(FracRect.parse(["x": 0, "y": 0, "w": 0, "h": 1]) == nil)
    }

    /// get_state rounds to two decimals, so a frame fed straight back has to fit.
    @Test func acceptsRoundedFullScreenFrames() {
        #expect(FracRect.parse(["x": 0, "y": 0, "w": 1, "h": 1]) != nil)
    }

    @Test func rejectsAMissingComponent() {
        #expect(FracRect.parse(["x": 0, "y": 0, "w": 1]) == nil)
        #expect(FracRect.parse(nil) == nil)
    }
}
