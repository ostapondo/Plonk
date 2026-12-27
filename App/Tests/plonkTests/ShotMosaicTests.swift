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
        var interaction = AnnotationInteraction()
        interaction.beginMosaic(at: ImageFit.unitPoint(start, in: fitted), blockSize: 16)
        let mark = try #require(interaction.live)
        #expect(source.render(mark, clippedTo: clip) == nil)
        let unitEnd = ImageFit.unitPoint(end, in: fitted)
        interaction.drag(to: unitEnd, constrainedIn: source.viewport.size)
        #expect(interaction.live?.points.last == unitEnd)
        let constraintChanged = interaction.updateShiftConstraint(in: nil)
        #expect(!constraintChanged)
        interaction.end(at: unitEnd, constrainedIn: source.viewport.size, mosaicSource: source, mosaicClip: clip)
        let patch = try #require(interaction.annotations.first?.mosaic)
        #expect(patch.rect == CGRect(x: 10, y: 11, width: 15, height: 22))
        #expect(patch.image.width == 15 && patch.image.height == 22)
    }

    @Test func subpixelDragCommitsOnePixelAndInvalidGesturesKeepRedo() throws {
        let source = ShotMosaicSource(bitmap: try bitmap())
        let start = unit(20.1, 20.1, in: source.viewport)
        var interaction = AnnotationInteraction()
        interaction.beginMosaic(at: start, blockSize: 16)
        interaction.end(at: unit(20.2, 20.2, in: source.viewport), mosaicSource: source)
        let first = try #require(interaction.annotations.first)
        #expect(interaction.selectedID == first.id)
        #expect(first.mosaic?.rect == CGRect(x: 20, y: 20, width: 1, height: 1))
        interaction.undo()
        #expect(interaction.selectedID == nil)

        for end in [start, unit(25, 20.1, in: source.viewport), unit(20.1, 25, in: source.viewport)] {
            interaction.beginMosaic(at: start, blockSize: 24)
            interaction.end(at: end, mosaicSource: source)
            #expect(interaction.live == nil)
            #expect(interaction.selectedID == nil)
            #expect(interaction.annotations.isEmpty && interaction.canRedo)
        }
        interaction.beginMosaic(at: start, blockSize: 24)
        interaction.drag(to: unit(25, 25, in: source.viewport))
        interaction.cancel()
        #expect(interaction.live == nil && interaction.canRedo)
        interaction.redo()
        #expect(interaction.annotations.first == first)
        interaction.undo()
        draw(&interaction, in: source, from: (30, 30), to: (40, 40), blockSize: 24)
        #expect(!interaction.canRedo)
    }

    @Test func changingTheSelectedBlockSizeResamplesItsPatchAndUndoesInOneStep() throws {
        let bitmap = try bitmap()
        let source = ShotMosaicSource(bitmap: bitmap)
        let marks = ShotMarkup(mosaicSource: source)
        draw(&marks.interaction, in: source, from: (10, 10), to: (58, 42))
        let original = try #require(marks.interaction.selectedMark)
        let session = ShotAnnotationState(defaults: .init())
        let size = marks.mosaicSize(in: session)

        marks.sizeEditingChanged(true, kind: .mosaic)
        size.wrappedValue = 8
        size.wrappedValue = 4
        marks.sizeEditingChanged(false, kind: .mosaic)
        let updated = try #require(marks.interaction.selectedMark)
        #expect(updated.id == original.id)
        #expect(updated.mosaicBlockSize == 4)
        #expect(updated.mosaic?.rect == original.mosaic?.rect)
        #expect(updated.mosaic?.sampledRect == original.mosaic?.sampledRect)
        var reference = AnnotationInteraction()
        draw(&reference, in: source, from: (10, 10), to: (58, 42), blockSize: 4)
        let actual = try #require(updated.mosaic?.image.dataProvider?.data) as Data
        let expected = try #require(reference.annotations.first?.mosaic?.image.dataProvider?.data) as Data
        #expect(actual == expected)
        marks.stepHistory(redo: false)
        #expect(marks.interaction.selectedMark == original)
        marks.stepHistory(redo: true)
        #expect(marks.interaction.selectedMark == updated)
    }

    @Test(arguments: [1, 2])
    func cropAndHandoffKeepTheGridAndBothHistoryStacks(_ scale: Int) throws {
        let bitmap = try bitmap(scale: scale)
        let source = ShotMosaicSource(bitmap: bitmap)
        var interaction = AnnotationInteraction()
        draw(&interaction, in: source, from: (16, 16), to: (59, 33))
        draw(&interaction, in: source, from: (2, 2), to: (12, 12), blockSize: 24)
        interaction.undo()
        let rect = CGRect(x: 21, y: 7, width: 40, height: 42)
        let crop = try #require(ShotCrop(bitmap: bitmap, rect: rect, history: interaction.history))
        let output = try png(crop.rendered())
        let patch = try #require(interaction.annotations.first?.mosaic)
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

        let expanded = try #require(ShotCrop(bitmap: bitmap, rect: source.viewport, history: interaction.history))
        #expect(try matches(png(expanded.rendered()), at: (16, 24), .green))
        var handedOff = AnnotationInteraction(history: crop.history)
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
        var interaction = AnnotationInteraction()
        draw(&interaction, in: source, from: (21, 21), to: (28, 27), blockSize: 5)
        let patch = try #require(interaction.annotations.first?.mosaic)
        let rep = NSBitmapImageRep(cgImage: patch.image)
        #expect(try matches(rep, at: (3, 3), .green))
        #expect(try matches(rep, at: (4, 3), .white))
        #expect(try matches(rep, at: (3, 4), .white))
    }

    @Test func baseEdgesExtendAndOnlyCommittedMarksAppearInPNG() throws {
        let bitmap = try bitmap()
        let source = ShotMosaicSource(bitmap: bitmap)
        let full = source.viewport
        var interaction = AnnotationInteraction()
        interaction.begin(.pen, at: unit(2, 24.5, in: full), color: AnnotationColor.red.index, width: 2 / 64.0)
        interaction.end(at: unit(62, 24.5, in: full))
        draw(&interaction, in: source, from: (12, 16), to: (59, 40))
        draw(&interaction, in: source, from: (57, 43), to: (64, 49), blockSize: 24)
        interaction.begin(.pen, at: unit(24.5, 20, in: full), color: AnnotationColor.blue.index, width: 2 / 64.0)
        interaction.end(at: unit(24.5, 30, in: full))
        interaction.beginMosaic(at: unit(15, 16, in: full), blockSize: 32)
        interaction.drag(to: unit(51, 40, in: full))
        let draft = try #require(interaction.live.flatMap { source.render($0) })
        #expect(draft.rect == CGRect(x: 15, y: 16, width: 36, height: 24))

        let crop = try #require(ShotCrop(bitmap: bitmap, rect: full, history: interaction.history))
        let output = try png(crop.rendered())
        // The stroke where no mosaic reaches it, not `Color.red` itself: what SwiftUI resolves
        // that to depends on the SDK, and the rendered pixel does not move with it.
        let red = try #require(output.colorAt(x: 4, y: 24)?.usingColorSpace(.sRGB))
        #expect(red.redComponent > 0.9 && red.greenComponent < 0.4 && red.blueComponent < 0.4)
        #expect(try matches(output, at: (10, 24), red))
        #expect(try matches(output, at: (18, 24), red))
        #expect(try matches(output, at: (24, 24), NSColor(AnnotationColor.blue.paint)))
        #expect(try matches(output, at: (63, 48), .orange))
        #expect(try matches(output, at: (31, 39), .green))
        #expect(try matches(output, at: (31, 40), .white))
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

        var interaction = AnnotationInteraction()
        draw(
            &interaction, in: source, from: (first.minX, first.minY), to: (first.maxX, first.maxY), blockSize: firstSize
        )
        let firstOnly = try png(image.annotated(with: interaction.annotations, pixelViewport: viewport))

        var reference = AnnotationInteraction()
        draw(
            &reference, in: source, from: (second.minX, second.minY), to: (second.maxX, second.maxY),
            blockSize: secondSize)
        let secondOnly = try png(image.annotated(with: reference.annotations, pixelViewport: viewport))
        #expect(firstOnly.colorAt(x: 30, y: 24) != secondOnly.colorAt(x: 30, y: 24))
        let affected = first.union(second)
        let expected: (CGPoint) -> NSBitmapImageRep = { second.contains($0) ? secondOnly : firstOnly }

        let end = unit(second.maxX, second.maxY, in: viewport)
        interaction.beginMosaic(at: ImageFit.unitPoint(second.origin, in: viewport), blockSize: secondSize)
        interaction.drag(to: end)
        let editorPreview = AnnotatedImage(
            image: image,
            preview: .init(annotations: interaction.annotations, live: interaction.live),
            pixelViewport: viewport, mosaicSource: source)
        let quickPreview = QuickShotMarkupView(frame: viewport, image: bitmap.image, mosaicSource: source)
        let marks = ShotMarkup()
        marks.interaction = interaction
        quickPreview.show(marks, clippedTo: viewport, pixelSelection: viewport)
        let editorPixels = try renderPreview(editorPreview, size: viewport.size)
        let quickPixels = try renderPreview(quickPreview.rootView, size: viewport.size)
        #expect(firstMismatch(in: affected, actual: editorPixels, expected: expected) == nil)
        #expect(firstMismatch(in: affected, actual: quickPixels, expected: expected) == nil)

        let whileDragging = try #require(ShotCrop(bitmap: bitmap, rect: viewport, history: interaction.history))
        #expect(try firstMismatch(in: viewport, actual: png(whileDragging.rendered())) { _ in firstOnly } == nil)
        interaction.end(at: end, mosaicSource: source)
        let crop = try #require(ShotCrop(bitmap: bitmap, rect: viewport, history: interaction.history))
        let committed = try png(crop.rendered())
        #expect(firstMismatch(in: affected, actual: committed, expected: expected) == nil)
        interaction.undo()
        let undone = try png(image.annotated(with: interaction.annotations, pixelViewport: viewport))
        #expect(firstMismatch(in: viewport, actual: undone) { _ in firstOnly } == nil)
        interaction.redo()
        let redone = try png(image.annotated(with: interaction.annotations, pixelViewport: viewport))
        #expect(firstMismatch(in: viewport, actual: redone) { _ in committed } == nil)
    }

    @Test(arguments: [CGFloat(1), 0.5])
    func overlappingMosaicWithEqualSizesMatchesOneContinuousStroke(_ opacity: CGFloat) throws {
        let bitmap = try bitmap(opacity: opacity)
        let source = ShotMosaicSource(bitmap: bitmap)
        var interaction = AnnotationInteraction()
        draw(&interaction, in: source, from: (17, 17), to: (43, 41))
        draw(&interaction, in: source, from: (29, 17), to: (56, 41))
        var reference = AnnotationInteraction()
        draw(&reference, in: source, from: (17, 17), to: (56, 41))
        let image = try #require(bitmap.crop(source.viewport))
        let actual = try png(image.annotated(with: interaction.annotations, pixelViewport: source.viewport))
        let expected = try png(image.annotated(with: reference.annotations, pixelViewport: source.viewport))
        #expect(firstMismatch(in: source.viewport, actual: actual) { _ in expected } == nil)
    }

    private func renderPreview(_ view: some View, size: CGSize) throws -> NSBitmapImageRep {
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
        let pixels = try #require(renderer.cgImage)
        let data = try #require(NSBitmapImageRep(cgImage: pixels).representation(using: .png, properties: [:]))
        return try #require(NSBitmapImageRep(data: data))
    }

    private func firstMismatch(
        in rect: CGRect, actual: NSBitmapImageRep,
        expected: (CGPoint) -> NSBitmapImageRep
    ) -> CGPoint? {
        for y in Int(rect.minY)..<Int(rect.maxY) {
            for x in Int(rect.minX)..<Int(rect.maxX) {
                let point = CGPoint(x: x, y: y)
                if actual.colorAt(x: x, y: y) != expected(point).colorAt(x: x, y: y) { return point }
            }
        }
        return nil
    }

    private func draw(
        _ interaction: inout AnnotationInteraction, in source: ShotMosaicSource,
        from: (CGFloat, CGFloat), to: (CGFloat, CGFloat), blockSize: Int = 16
    ) {
        interaction.beginMosaic(at: unit(from.0, from.1, in: source.viewport), blockSize: blockSize)
        interaction.end(at: unit(to.0, to.1, in: source.viewport), mosaicSource: source)
    }

    private func unit(_ x: CGFloat, _ y: CGFloat, in rect: CGRect) -> CGPoint {
        ImageFit.unitPoint(CGPoint(x: x, y: y), in: rect)
    }

    private func bitmap(scale: Int = 1, opacity: CGFloat = 1) throws -> ShotBitmap {
        let context = try #require(
            CGContext(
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
        return ShotBitmap(
            image: try #require(context.makeImage()),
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
