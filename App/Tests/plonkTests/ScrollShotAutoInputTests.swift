import Testing
@testable import plonk

struct ScrollShotAutoInputTests {
    @Test(arguments: [(100.0, 80), (300.0, 180), (1_000.0, 480)])
    func deliversTheClampedSpeedAtSixtyTicksPerSecond(height: Double, speed: Int) {
        var input = ScrollShotAutoInput(height: height)
        var total = 0
        for tick in 1...60 {
            let points = input.nextDelta()
            input.record(points, at: UInt64(tick))
            _ = input.confirm(through: UInt64(tick))
            total += points
        }
        #expect(total == speed)
    }

    @Test func aSlowMatchCanOnlyConfirmDeliveryAtOrBeforeItsFrame() {
        var input = ScrollShotAutoInput(height: 100)
        for tick in 1...15 {
            input.record(input.nextDelta(), at: UInt64(tick))
        }
        for tick in 16...60 {
            input.record(input.nextDelta(), at: UInt64(tick))
        }
        #expect(input.nextDelta() == 0)
        let confirmed = input.confirm(through: 15)
        let repeated = input.confirm(through: 15)
        #expect(confirmed)
        #expect(!repeated)
        var resumed = 0
        for tick in 61...120 {
            let points = input.nextDelta()
            input.record(points, at: UInt64(tick))
            resumed += points
        }
        #expect(resumed == 20)
    }
}
