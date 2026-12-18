import CoreGraphics
import Foundation
import Testing
@testable import plonk

struct ScrollShotStitcherTests {
    @Test func manualRecoveryRequiresTheReferenceFrameBeforeAppending() throws {
        let page = try pageImage()
        let first = try #require(page.cropping(to: CGRect(x: 0, y: 0, width: 128, height: 128)))
        let near = try #require(page.cropping(to: CGRect(x: 0, y: 36, width: 128, height: 128)))
        var stitcher = ScrollShotStitcher()
        #expect(stitcher.append(first) == .accepted)
        #expect(stitcher.append(near, requiresReference: true) == .rejected)
        #expect(stitcher.append(first, requiresReference: true) == .unchanged)
        #expect(stitcher.append(near) == .accepted)
    }

    @Test func appendsOnlyNewRowsAfterVerifiedOverlap() throws {
        let page = try pageImage()
        let first = try #require(page.cropping(to: CGRect(x: 0, y: 0, width: 128, height: 128)))
        let next = try #require(page.cropping(to: CGRect(x: 0, y: 36, width: 128, height: 128)))
        var stitcher = ScrollShotStitcher()
        #expect(stitcher.append(first) == .accepted)
        #expect(stitcher.append(first) == .unchanged)
        #expect(stitcher.append(next) == .accepted)
        #expect(stitcher.append(first) == .rejected)
        #expect(stitcher.snapshot.render()?.height == 164)
        #expect(stitcher.snapshot.render()?.width == 128)
    }

    @Test func keepsAcceptedFrameWhenOverlapIsTooSmall() throws {
        let page = try pageImage()
        let first = try #require(page.cropping(to: CGRect(x: 0, y: 0, width: 128, height: 128)))
        let far = try #require(page.cropping(to: CGRect(x: 0, y: 112, width: 128, height: 128)))
        let near = try #require(page.cropping(to: CGRect(x: 0, y: 36, width: 128, height: 128)))
        var stitcher = ScrollShotStitcher()
        #expect(stitcher.append(first) == .accepted)
        #expect(stitcher.append(far) == .rejected)
        #expect(stitcher.snapshot.render()?.height == 128)
        #expect(stitcher.append(near) == .accepted)
    }

    @Test func theRenderedSeamsMatchTheOriginalRowsAndSnapshotsStayStable() throws {
        let page = try pageImage()
        func frame(at y: Int, height: Int = 128) throws -> CGImage {
            try #require(page.cropping(to: CGRect(x: 0, y: y, width: 128, height: height)))
        }
        var stitcher = ScrollShotStitcher()
        for y in [0, 36] {
            let outcome = stitcher.append(try frame(at: y))
            #expect(outcome == .accepted)
        }
        let beforeOutput = stitcher.snapshot
        let third = stitcher.append(try frame(at: 72))
        #expect(third == .accepted)

        let output = try #require(beforeOutput.render())
        #expect(output.height == 164)
        let expectedOutput = try rgb(frame(at: 0, height: 164))
        #expect(try rgb(output) == expectedOutput)
        let final = try #require(stitcher.snapshot.render())
        #expect(final.height == 200)
        let expectedFinal = try rgb(frame(at: 0, height: 200))
        #expect(try rgb(final) == expectedFinal)
    }

    @Test(arguments: [(true, false), (false, true), (true, true)])
    func autoScrollReachesTheLastRowAndKeepsOneCopyOfFixedChrome(header: Bool, footer: Bool) throws {
        let page = try pageImage()
        let top = try #require(page.cropping(to: CGRect(x: 0, y: 164, width: page.width, height: 12)))
        let bottom = try #require(page.cropping(to: CGRect(x: 0, y: 20, width: page.width, height: 16)))
        let bodyHeight = 88
        func frame(with body: CGImage) throws -> CGImage {
            var image = ScrollShotImage()
            if header { image.append(top) }
            image.append(body)
            if footer { image.append(bottom) }
            return try #require(image.render())
        }
        var stitcher = ScrollShotStitcher()
        var progress = ScrollShotProgress(defaultMode: .automatic)
        let last = page.height - bodyHeight
        for y in [0, 17, 35, 51, 68, 84, 102, 118, 134, last] {
            let body = try #require(page.cropping(to: CGRect(x: 0, y: y, width: page.width, height: bodyHeight)))
            let update = stitcher.append(try frame(with: body))
            #expect(update == .accepted)
            progress.receive(update, observation: y == 0 ? nil : .batch(points: 17))
            #expect(progress.mode == .automatic)
        }
        let end = try #require(page.cropping(to: CGRect(x: 0, y: last, width: page.width, height: bodyHeight)))
        for _ in 0..<3 {
            let update = stitcher.append(try frame(with: end))
            #expect(update == .unchanged)
            progress.receive(update, observation: .batch(points: 17))
        }
        progress.reachBottom()
        #expect(progress.phase == .bottom)
        #expect(!progress.canPostAutomatically)
        let result = try #require(stitcher.snapshot.render())
        #expect(try rgb(result) == rgb(frame(with: page)))
    }

    @Test(arguments: [true, false])
    func stopsAtTheHeightOrAreaLimitWithoutChangingTheAcceptedImage(_ heightLimit: Bool) throws {
        let page = try pageImage()
        let first = try #require(page.cropping(to: CGRect(x: 0, y: 0, width: 128, height: 128)))
        let next = try #require(page.cropping(to: CGRect(x: 0, y: 36, width: 128, height: 128)))
        var stitcher = if heightLimit {
            ScrollShotStitcher(maximumHeight: 163)
        } else {
            ScrollShotStitcher(maximumPixels: 128 * 164 - 1)
        }
        let firstUpdate = stitcher.append(first)
        let nextUpdate = stitcher.append(next)
        #expect(firstUpdate == .accepted)
        #expect(nextUpdate == .full)
        #expect(stitcher.snapshot.height == 128)
        #expect(stitcher.snapshot.width == 128)
    }

    @Test func dimensionAndContentChangesCannotReplaceTheReference() throws {
        let page = try pageImage()
        let first = try #require(page.cropping(to: CGRect(x: 0, y: 0, width: 128, height: 128)))
        let narrower = try #require(page.cropping(to: CGRect(x: 0, y: 0, width: 96, height: 128)))
        let canvas = try #require(ScrollShotImage.canvas(width: 128, height: 128))
        canvas.setFillColor(red: 1, green: 0.2, blue: 0, alpha: 1)
        canvas.fill(CGRect(x: 0, y: 0, width: 128, height: 128))
        let changed = try #require(canvas.makeImage())
        var stitcher = ScrollShotStitcher()
        let firstUpdate = stitcher.append(first)
        let sizeUpdate = stitcher.append(narrower)
        let contentUpdate = stitcher.append(changed)
        let restored = stitcher.append(first)

        #expect(firstUpdate == .accepted)
        #expect(sizeUpdate == .rejected)
        #expect(contentUpdate == .rejected)
        #expect(restored == .unchanged)
        #expect(stitcher.snapshot.height == 128)
    }

    private func rgb(_ image: CGImage) throws -> [UInt8] {
        let context = try #require(ScrollShotImage.canvas(width: image.width, height: image.height))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let data = try #require(context.data).assumingMemoryBound(to: UInt8.self)
        return (0..<(image.width * image.height * 4)).compactMap { $0 % 4 == 3 ? nil : data[$0] }
    }

    private func pageImage() throws -> CGImage {
        let width = 128
        let height = 240
        let bytes = (0..<(width * height)).map { index -> UInt8 in
            let x = index % width / 4
            let y = index / width / 4
            return UInt8(truncatingIfNeeded: (x * 739 ^ y * 11311 ^ x * y * 107) >> 3)
        }
        let provider = try #require(CGDataProvider(data: Data(bytes) as CFData))
        return try #require(CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 8,
                                    bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                                    bitmapInfo: [], provider: provider, decode: nil,
                                    shouldInterpolate: false, intent: .defaultIntent))
    }
}
