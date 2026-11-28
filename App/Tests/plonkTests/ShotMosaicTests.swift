import AppKit
import SwiftUI
import Testing
@testable import plonk

@MainActor
struct ShotMosaicTests {
    @Test(arguments: [1, 2])
    func reversedDragRoundsOutAndClipsToTheSelection(_ scale: Int) throws {
        let source = ShotMosaicSource(bitmap: try bitmap(scale: scale))
        let clip = CGRect(x: 10, y: 10, width: 30, height: 30)
        let start = CGPoint(x: 24.4 / CGFloat(scale), y: 32.2 / CGFloat(scale))
        let end = CGPoint(x: -2 / CGFloat(scale), y: 11.2 / CGFloat(scale))
        let fitted = CGRect(origin: .zero, size: CGSize(width: 64 / CGFloat(scale), height: 49 / CGFloat(scale)))
        var history = AnnotationHistory()
        history.beginMosaic(at: ImageFit.unitPoint(start, in: fitted), blockSize: 16)
        let mark = try #require(history.live)
        #expect(source.render(mark, clippedTo: clip) == nil)
        history.end(at: ImageFit.unitPoint(end, in: fitted), mosaicSource: source, mosaicClip: clip)
        let patch = try #require(history.annotations.first?.mosaic)
        #expect(patch.rect == CGRect(x: 10, y: 11, width: 15, height: 22))
        #expect(patch.image.width == 15 && patch.image.height == 22)
    }

    @Test func subpixelDragCommitsOnePixelAndInvalidGesturesKeepRedo() throws {
        let source = ShotMosaicSource(bitmap: try bitmap())
        let start = unit(20.1, 20.1, in: source.viewport)
        var history = AnnotationHistory()
        history.beginMosaic(at: start, blockSize: 16)
        history.end(at: unit(20.2, 20.2, in: source.viewport), mosaicSource: source)
        let first = try #require(history.annotations.first)
        #expect(first.mosaic?.rect == CGRect(x: 20, y: 20, width: 1, height: 1))
        history.undo()

        for end in [start, unit(25, 20.1, in: source.viewport), unit(20.1, 25, in: source.viewport)] {
            history.beginMosaic(at: start, blockSize: 24)
            history.end(at: end, mosaicSource: source)
            #expect(history.live == nil)
            #expect(history.annotations.isEmpty && history.canRedo)
        }
        history.beginMosaic(at: start, blockSize: 24)
        history.drag(to: unit(25, 25, in: source.viewport))
        history.cancel()
        #expect(history.live == nil && history.canRedo)
        history.redo()
        #expect(history.annotations.first == first)
        history.undo()
        draw(&history, in: source, from: (30, 30), to: (40, 40), blockSize: 24)
        #expect(!history.canRedo)
    }

    @Test(arguments: [1, 2])
    func cropAndHandoffKeepTheGridAndBothHistoryStacks(_ scale: Int) throws {
        let bitmap = try bitmap(scale: scale)
        let source = ShotMosaicSource(bitmap: bitmap)
        var history = AnnotationHistory()
        draw(&history, in: source, from: (16, 16), to: (59, 33))
        draw(&history, in: source, from: (2, 2), to: (12, 12), blockSize: 24)
        history.undo()
        let rect = CGRect(x: 21, y: 7, width: 40, height: 42)
        let crop = try #require(ShotCrop(bitmap: bitmap, rect: rect, history: history))
        let output = try png(crop.rendered())
        let patch = try #require(history.annotations.first?.mosaic)
        let patchPixels = NSBitmapImageRep(cgImage: patch.image)
        let original = NSBitmapImageRep(cgImage: bitmap.image)
        let sourceBlue = try #require(original.colorAt(x: 40, y: 24))
        #expect(try matches(patchPixels, at: (15, 8), .green))
        #expect(try matches(patchPixels, at: (16, 8), sourceBlue))
        // Compare against the same color from the unmarked part of the rendered image.
        let blue = try #require(output.colorAt(x: 19, y: 33))

        #expect(output.pixelsWide == 40 && output.pixelsHigh == 42)
        #expect(try matches(output, at: (10, 17), .green))
        #expect(try matches(output, at: (11, 17), blue))
        #expect(try matches(output, at: (11, 8), .white))

        let expanded = try #require(ShotCrop(bitmap: bitmap, rect: source.viewport, history: history))
        #expect(try matches(png(expanded.rendered()), at: (16, 24), .green))
        var handedOff = crop.history
        #expect(handedOff.canUndo && handedOff.canRedo)
        handedOff.undo()
        handedOff.redo()
        handedOff.redo()
        #expect(handedOff.annotations.map(\.mosaicBlockSize) == [16, 24])
        #expect(handedOff.annotations.last?.mosaic?.rect == CGRect(x: 2, y: 2, width: 10, height: 10))
        draw(&handedOff, in: crop.mosaicSource, from: (22, 24), to: (56, 47))
        let edited = try png(crop.image.annotated(with: handedOff.annotations, pixelViewport: rect))
        #expect(try matches(edited, at: (10, 33), .green))
        #expect(try matches(edited, at: (11, 33), blue))
    }

    @Test func oddBlockSizeKeepsHardPixelBoundaries() throws {
        let source = ShotMosaicSource(bitmap: try bitmap())
        var history = AnnotationHistory()
        draw(&history, in: source, from: (21, 21), to: (28, 27), blockSize: 5)
        let patch = try #require(history.annotations.first?.mosaic)
        let rep = NSBitmapImageRep(cgImage: patch.image)
        #expect(try matches(rep, at: (3, 3), .green))
        #expect(try matches(rep, at: (4, 3), .white))
        #expect(try matches(rep, at: (3, 4), .white))
    }

    @Test func baseEdgesExtendAndOnlyCommittedMarksCompositeInOrder() throws {
        let bitmap = try bitmap()
        let source = ShotMosaicSource(bitmap: bitmap)
        let full = source.viewport
        var history = AnnotationHistory()
        history.begin(.pen, at: unit(2, 24.5, in: full), color: AnnotationColor.red.index, width: 2 / 64.0)
        history.end(at: unit(62, 24.5, in: full))
        draw(&history, in: source, from: (12, 16), to: (59, 40))
        draw(&history, in: source, from: (57, 43), to: (64, 49), blockSize: 24)
        history.begin(.pen, at: unit(24.5, 20, in: full), color: AnnotationColor.blue.index, width: 2 / 64.0)
        history.end(at: unit(24.5, 30, in: full))
        history.beginMosaic(at: unit(15, 16, in: full), blockSize: 32)
        history.drag(to: unit(51, 40, in: full))
        let draft = try #require(history.live.flatMap { source.render($0) })
        #expect(draft.rect == CGRect(x: 15, y: 16, width: 36, height: 24))

        let crop = try #require(ShotCrop(bitmap: bitmap, rect: full, history: history))
        let output = try png(crop.rendered())
        #expect(try matches(output, at: (10, 24), NSColor(AnnotationColor.red.paint)))
        #expect(try matches(output, at: (18, 24), .green))
        #expect(try matches(output, at: (24, 24), NSColor(AnnotationColor.blue.paint)))
        #expect(try matches(output, at: (63, 48), .orange))
        #expect(try matches(output, at: (31, 39), .green))
        #expect(try matches(output, at: (31, 40), .white))
    }

    private func draw(_ history: inout AnnotationHistory, in source: ShotMosaicSource,
                      from: (CGFloat, CGFloat), to: (CGFloat, CGFloat), blockSize: Int = 16) {
        history.beginMosaic(at: unit(from.0, from.1, in: source.viewport), blockSize: blockSize)
        history.end(at: unit(to.0, to.1, in: source.viewport), mosaicSource: source)
    }

    private func unit(_ x: CGFloat, _ y: CGFloat, in rect: CGRect) -> CGPoint {
        ImageFit.unitPoint(CGPoint(x: x, y: y), in: rect)
    }

    private func bitmap(scale: Int = 1) throws -> ShotBitmap {
        let context = try #require(CGContext(
            data: nil, width: 64, height: 49, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        func fill(_ color: NSColor, _ x: Int, _ y: Int, _ width: Int, _ height: Int) {
            context.setFillColor(color.cgColor)
            context.fill(CGRect(x: x, y: 49 - y - height, width: width, height: height))
        }
        fill(.white, 0, 0, 64, 49)
        for y in [22, 38] {
            fill(.green, 22, y, 4, 4)
            fill(.blue, 38, y, 4, 4)
        }
        fill(.orange, 58, 48, 4, 1)
        return ShotBitmap(image: try #require(context.makeImage()),
                          displaySize: CGSize(width: 64 / CGFloat(scale), height: 49 / CGFloat(scale)))
    }

    private func png(_ image: NSImage?) throws -> NSBitmapImageRep {
        let image = try #require(image)
        let data = try #require(ScreenshotManager.pngData(from: image))
        return try #require(NSBitmapImageRep(data: data))
    }

    private func matches(_ rep: NSBitmapImageRep, at pixel: (Int, Int), _ color: NSColor) throws -> Bool {
        let actual = try #require(rep.colorAt(x: pixel.0, y: pixel.1)?.usingColorSpace(.sRGB))
        let expected = try #require(color.usingColorSpace(.sRGB))
        return abs(actual.redComponent - expected.redComponent) < 0.1
            && abs(actual.greenComponent - expected.greenComponent) < 0.1
            && abs(actual.blueComponent - expected.blueComponent) < 0.1
            && actual.alphaComponent > 0.99
    }
}
