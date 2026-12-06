import Testing
@testable import plonk

struct ScrollShotOverlapTests {
    @Test func competingDownwardOffsetsRejectAnOtherwiseMatchingSeam() {
        let height = 128
        let repeated = (0..<height).map { UInt8(($0 % 16) * 12) }
        let previous = [UInt8](repeating: 255, count: 8) + repeated.dropFirst(8)
        let current = repeated.dropLast(8) + [UInt8](repeating: 254, count: 8)
        let overlap = ScrollShotOverlap(previous: samples(previous), current: samples(Array(current)), height: height)
        #expect(!overlap.matches(displacement: 0))
        #expect(overlap.matches(displacement: 16))
        #expect(overlap.matches(displacement: 32))
        #expect(!overlap.matches(displacement: -16))
        #expect(!overlap.confirms(downwardDisplacement: 16))
    }

    @Test func eachHalfMustAgreeWithTheCandidateOffset() {
        let previous = (0..<128).map { UInt8($0) }
        let current = Array(previous.dropFirst(16)) + Array(128..<144)
        var scrolled = samples(current)
        // The mismatch is below one percent overall but above it in the lower half.
        let pixel = (100 * 16) * 4
        for i in pixel..<(pixel + 40) { scrolled[i] = 255 }
        let overlap = ScrollShotOverlap(previous: samples(previous), current: scrolled, height: previous.count)
        #expect(!overlap.matches(displacement: 16))
    }

    private func samples(_ rows: [UInt8]) -> [UInt8] {
        rows.flatMap { row in (0..<16).flatMap { _ in [row, row, row, 255] } }
    }
}
