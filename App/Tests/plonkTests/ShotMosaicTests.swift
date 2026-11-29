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
        #expect(source.rect(for: mark, clippedTo: clip) == nil)
        let unitEnd = ImageFit.unitPoint(end, in: fitted)
        history.drag(to: unitEnd, squareIn: source.viewport.size)
        #expect(history.live?.points.last == unitEnd)
        let constraintChanged = history.updateSquareConstraint(in: nil)
        #expect(!constraintChanged)
        history.end(at: unitEnd, squareIn: source.viewport.size, mosaicSource: source, mosaicClip: clip)
        let committed = try #require(history.annotations.first)
        #expect(committed.mosaic == ShotMosaic(blockSize: 16, rect: CGRect(x: 10, y: 11, width: 15, height: 22)))
        #expect(committed.points.isEmpty)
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
        // Compare against the same color from the unmarked part of the rendered image.
        let blue = try #require(output.colorAt(x: 19, y: 33))

        #expect(output.pixelsWide == 40 && output.pixelsHigh == 42)
        #expect(try matches(output, at: (10, 17), .green))
        #expect(try matches(output, at: (11, 17), blue))
        #expect(try matches(output, at: (11, 8), .white))

        let expanded = try #require(ShotCrop(bitmap: bitmap, rect: source.viewport, history: history))
        let expandedImage = try #require(expanded.rendered())
        #expect(try matches(png(expandedImage), at: (16, 24), .green))
        let expandedBitmap = try #require(ShotBitmap(capture: expandedImage))
        let reference = try png(expandedBitmap.crop(rect))
        #expect(firstMismatch(in: CGRect(origin: .zero, size: rect.size), actual: output) { _ in reference } == nil)
        var handedOff = crop.history
        #expect(handedOff.canUndo && handedOff.canRedo)
        handedOff.undo()
        handedOff.redo()
        handedOff.redo()
        #expect(handedOff.annotations.compactMap { $0.mosaic?.blockSize } == [16, 24])
        #expect(handedOff.annotations.last?.mosaic?.rect == CGRect(x: 2, y: 2, width: 10, height: 10))
        draw(&handedOff, in: crop.mosaicSource, from: (22, 24), to: (56, 47))
        let edited = try png(crop.image.annotated(with: handedOff.annotations, pixelViewport: rect,
                                                  mosaicSource: crop.mosaicSource))
        #expect(try matches(edited, at: (10, 33), .green))
        #expect(try matches(edited, at: (11, 33), blue))
    }

    @Test func oddBlockSizeKeepsHardPixelBoundaries() throws {
        let bitmap = try bitmap()
        let source = ShotMosaicSource(bitmap: bitmap)
        var history = AnnotationHistory()
        draw(&history, in: source, from: (21, 21), to: (28, 27), blockSize: 5)
        let crop = try #require(ShotCrop(bitmap: bitmap, rect: source.viewport, history: history))
        let rep = try png(crop.rendered())
        #expect(try matches(rep, at: (24, 24), .green))
        #expect(try matches(rep, at: (25, 24), .white))
        #expect(try matches(rep, at: (24, 25), .white))
    }

    @Test func baseEdgesExtendPastCompleteMosaicBlocks() throws {
        let bitmap = try bitmap()
        let source = ShotMosaicSource(bitmap: bitmap)
        let full = source.viewport
        var history = AnnotationHistory()
        draw(&history, in: source, from: (12, 16), to: (59, 40))
        draw(&history, in: source, from: (57, 43), to: (64, 49), blockSize: 24)

        let crop = try #require(ShotCrop(bitmap: bitmap, rect: full, history: history))
        let output = try png(crop.rendered())
        #expect(try matches(output, at: (63, 48), .orange))
        #expect(try matches(output, at: (31, 39), .green))
        #expect(try matches(output, at: (31, 40), .white))
    }

    @Test func exportWithoutMosaicSourceFailsOnlyForVisibleMosaic() throws {
        let bitmap = try bitmap()
        let source = ShotMosaicSource(bitmap: bitmap)
        var history = AnnotationHistory()
        draw(&history, in: source, from: (16, 16), to: (40, 40))
        let viewport = source.viewport
        let image = try #require(bitmap.crop(viewport))
        #expect(image.annotated(with: history.annotations, pixelViewport: viewport) == nil)

        let outside = CGRect(x: 0, y: 0, width: 16, height: 16)
        let cropped = try #require(bitmap.crop(outside))
        #expect(cropped.annotated(with: history.annotations, pixelViewport: outside) != nil)
    }

    @Test func exportFailsWhenOneVisibleMosaicCannotBeRendered() throws {
        let bitmap = try bitmap()
        let source = ShotMosaicSource(bitmap: bitmap)
        let viewport = source.viewport
        let image = try #require(bitmap.crop(viewport))
        var history = AnnotationHistory()
        let invalid = Annotation(kind: .mosaic, points: [], colorIndex: 0, width: 0,
                                 mosaic: ShotMosaic(blockSize: 0, rect: CGRect(x: 16, y: 16, width: 24, height: 24)))
        draw(&history, in: source, from: (22, 22), to: (38, 38))
        let marks = [invalid] + history.annotations
        #expect(image.annotated(with: marks, pixelViewport: viewport, mosaicSource: source) == nil)
    }

    @Test(arguments: [16, 4], [CGFloat(1), 0.5])
    func overlappingMosaicMatchesTheTopStrokeInPreviewAndPNG(_ firstSize: Int, _ opacity: CGFloat) throws {
        let bitmap = try bitmap(opacity: opacity)
        let source = ShotMosaicSource(bitmap: bitmap)
        let a = CGRect(x: 16, y: 16, width: 32, height: 20)
        let b = CGRect(x: 27, y: 18, width: 32, height: 23)
        let (first, second) = firstSize == 16 ? (a, b) : (b, a)
        let secondSize = firstSize == 16 ? 4 : 16
        let viewport = source.viewport
        let image = try #require(bitmap.crop(viewport))

        var history = AnnotationHistory()
        draw(&history, in: source, from: (first.minX, first.minY), to: (first.maxX, first.maxY), blockSize: firstSize)
        let firstOnly = try png(image.annotated(with: history.annotations, pixelViewport: viewport, mosaicSource: source))

        var reference = AnnotationHistory()
        draw(&reference, in: source, from: (second.minX, second.minY), to: (second.maxX, second.maxY),
             blockSize: secondSize)
        let secondOnly = try png(image.annotated(with: reference.annotations, pixelViewport: viewport, mosaicSource: source))
        #expect(firstOnly.colorAt(x: 30, y: 24) != secondOnly.colorAt(x: 30, y: 24))
        let affected = first.union(second)
        let expected: (CGPoint) -> NSBitmapImageRep = { second.contains($0) ? secondOnly : firstOnly }

        let end = unit(second.maxX, second.maxY, in: viewport)
        history.beginMosaic(at: ImageFit.unitPoint(second.origin, in: viewport), blockSize: secondSize)
        history.drag(to: end)
        let editorPreview = AnnotatedImage(image: image, annotations: history.annotations, live: history.live,
                                           pixelViewport: viewport, mosaicSource: source)
        let quickPreview = QuickShotMarkupView(frame: viewport, image: bitmap.image, mosaicSource: source)
        quickPreview.show(history, clippedTo: viewport, pixelSelection: viewport)
        let editorPixels = try renderPreview(editorPreview, size: viewport.size)
        let quickPixels = try renderPreview(quickPreview.rootView, size: viewport.size)
        #expect(firstMismatch(in: affected, actual: editorPixels, expected: expected) == nil)
        #expect(firstMismatch(in: affected, actual: quickPixels, expected: expected) == nil)

        let whileDragging = try #require(ShotCrop(bitmap: bitmap, rect: viewport, history: history))
        #expect(try firstMismatch(in: viewport, actual: png(whileDragging.rendered())) { _ in firstOnly } == nil)
        history.end(at: end, mosaicSource: source)
        let crop = try #require(ShotCrop(bitmap: bitmap, rect: viewport, history: history))
        let committed = try png(crop.rendered())
        #expect(firstMismatch(in: affected, actual: committed, expected: expected) == nil)
        history.undo()
        let undone = try png(image.annotated(with: history.annotations, pixelViewport: viewport, mosaicSource: source))
        #expect(firstMismatch(in: viewport, actual: undone) { _ in firstOnly } == nil)
        history.redo()
        let redone = try png(image.annotated(with: history.annotations, pixelViewport: viewport, mosaicSource: source))
        #expect(firstMismatch(in: viewport, actual: redone) { _ in committed } == nil)
    }

    @Test(arguments: [CGFloat(1), 0.5])
    func overlappingMosaicWithEqualSizesMatchesOneContinuousStroke(_ opacity: CGFloat) throws {
        let bitmap = try bitmap(opacity: opacity)
        let source = ShotMosaicSource(bitmap: bitmap)
        var history = AnnotationHistory()
        draw(&history, in: source, from: (17, 17), to: (43, 41))
        draw(&history, in: source, from: (29, 17), to: (56, 41))
        var reference = AnnotationHistory()
        draw(&reference, in: source, from: (17, 17), to: (56, 41))
        let image = try #require(bitmap.crop(source.viewport))
        let actual = try png(image.annotated(with: history.annotations, pixelViewport: source.viewport,
                                             mosaicSource: source))
        let expected = try png(image.annotated(with: reference.annotations, pixelViewport: source.viewport,
                                               mosaicSource: source))
        #expect(firstMismatch(in: source.viewport, actual: actual) { _ in expected } == nil)
    }

    private func renderPreview(_ view: some View, size: CGSize) throws -> NSBitmapImageRep {
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
        let pixels = try #require(renderer.cgImage)
        let data = try #require(NSBitmapImageRep(cgImage: pixels).representation(using: .png, properties: [:]))
        return try #require(NSBitmapImageRep(data: data))
    }

    private func firstMismatch(in rect: CGRect, actual: NSBitmapImageRep,
                               expected: (CGPoint) -> NSBitmapImageRep) -> CGPoint? {
        for y in Int(rect.minY)..<Int(rect.maxY) {
            for x in Int(rect.minX)..<Int(rect.maxX) {
                let point = CGPoint(x: x, y: y)
                if actual.colorAt(x: x, y: y) != expected(point).colorAt(x: x, y: y) { return point }
            }
        }
        return nil
    }

    private func draw(_ history: inout AnnotationHistory, in source: ShotMosaicSource,
                      from: (CGFloat, CGFloat), to: (CGFloat, CGFloat), blockSize: Int = 16) {
        history.beginMosaic(at: unit(from.0, from.1, in: source.viewport), blockSize: blockSize)
        history.end(at: unit(to.0, to.1, in: source.viewport), mosaicSource: source)
    }

    private func unit(_ x: CGFloat, _ y: CGFloat, in rect: CGRect) -> CGPoint {
        ImageFit.unitPoint(CGPoint(x: x, y: y), in: rect)
    }

    private func bitmap(scale: Int = 1, opacity: CGFloat = 1) throws -> ShotBitmap {
        let context = try #require(CGContext(
            data: nil, width: 64, height: 49, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setBlendMode(.copy)
        context.setAlpha(opacity)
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
