import CoreGraphics
import Testing

@testable import plonk

/// The example on the Ruler page answers to the setting it illustrates.
struct RulerSampleTests {
    @Test func theDefaultMeasuresTheWholeBar() {
        let measurement = RulerSample.measurement(tolerance: EdgeDetector.defaultTolerance)
        #expect(measurement.rect == CGRect(origin: .zero, size: RulerSample.bar))
        #expect(measurement.horizontalLabel == "520 pt")
        #expect(measurement.verticalLabel == "64 pt")
    }

    @Test func aLowToleranceStopsAtTheFaintLines() {
        let rect = RulerSample.measurement(tolerance: EdgeDetector.toleranceRange.lowerBound).rect
        #expect(rect == CGRect(x: 177, y: 0, width: 223, height: 64))
    }

    @Test func noToleranceRunsOffTheBar() {
        let rect = RulerSample.measurement(tolerance: EdgeDetector.toleranceRange.upperBound).rect
        #expect(rect == CGRect(origin: .zero, size: RulerSample.bar))
    }
}
