import AppKit
import SwiftUI
import Testing

@testable import plonk

@MainActor
struct ShotAnnotationLayerTests {
    @Test(arguments: Annotation.Kind.styleOrder)
    func drawingsStayAboveMosaicAndTransparentSamplesReplaceTheBase(_ kind: Annotation.Kind) throws {
        let bitmap = try makeBitmap(withDetail: true)
        let source = ShotMosaicSource(bitmap: bitmap)
        let viewport = source.viewport
        let image = try #require(bitmap.crop(viewport))
        let cleared = try #require(makeBitmap(withDetail: false).crop(viewport))
        var interaction = AnnotationInteraction()
        interaction.begin(kind, at: CGPoint(x: 3.5 / 32, y: 3.5 / 32), color: AnnotationColor.blue.index, width: 3 / 32)
        interaction.end(at: CGPoint(x: 8.5 / 32, y: 11.5 / 32))
        let expected = try png(cleared.annotated(with: interaction.annotations, pixelViewport: viewport))
        let beforeMosaic = try png(image.annotated(with: interaction.annotations, pixelViewport: viewport))
        #expect(beforeMosaic.colorAt(x: 12, y: 6)?.alphaComponent == 1)

        let end = CGPoint(x: 0.5, y: 0.5)
        interaction.beginMosaic(at: .zero, blockSize: 16)
        interaction.drag(to: end)
        let sample = try #require(interaction.live.flatMap { source.render($0) })
        #expect(NSBitmapImageRep(cgImage: sample.image).colorAt(x: 12, y: 6)?.alphaComponent == 0)
        let view = AnnotatedImage(
            image: image, preview: .init(annotations: interaction.annotations, live: interaction.live),
            pixelViewport: viewport, mosaicSource: source)
        let quick = QuickShotMarkupView(frame: viewport, image: bitmap.image, mosaicSource: source)
        let marks = ShotMarkup()
        marks.interaction = interaction
        quick.show(marks, clippedTo: viewport, pixelSelection: viewport)
        #expect(try firstMismatch(render(view, size: viewport.size), expected) == nil)
        #expect(try firstMismatch(render(quick.rootView, size: viewport.size), expected) == nil)

        interaction.end(at: end, mosaicSource: source)
        let crop = try #require(ShotCrop(bitmap: bitmap, rect: viewport, history: interaction.history))
        #expect(try firstMismatch(png(crop.rendered()), expected) == nil)
        let reversed = Array(interaction.annotations.reversed())
        #expect(try firstMismatch(png(image.annotated(with: reversed, pixelViewport: viewport)), expected) == nil)
        interaction.undo()
        #expect(interaction.annotations.map(\.kind) == [kind])
        #expect(
            try firstMismatch(
                png(image.annotated(with: interaction.annotations, pixelViewport: viewport)),
                beforeMosaic) == nil)
        interaction.undo()
        #expect(interaction.annotations.isEmpty)
        interaction.redo()
        #expect(interaction.annotations.map(\.kind) == [kind])
        interaction.redo()
        #expect(interaction.annotations.map(\.kind) == [kind, .mosaic])
        let redone = try png(image.annotated(with: interaction.annotations, pixelViewport: viewport))
        #expect(firstMismatch(redone, expected) == nil)
    }

    @Test func outputDrawsMultilineTextInTheCroppedOriginalPixels() throws {
        let context = try #require(
            CGContext(
                data: nil, width: 256, height: 180, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(NSColor.white.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: 256, height: 180))
        let bitmap = ShotBitmap(image: try #require(context.makeImage()), displaySize: CGSize(width: 128, height: 90))
        let rect = CGRect(x: 22, y: 6, width: 94, height: 102)
        var interaction = AnnotationInteraction()
        interaction.commitText(
            .text(
                at: CGPoint(x: 32.0 / 256, y: 16.0 / 180), content: "HHHHHHHHHHH\nII",
                style: .init(width: 14, color: .black), captureWidth: bitmap.displaySize.width))
        let crop = try #require(ShotCrop(bitmap: bitmap, rect: rect, history: interaction.history))
        let image = try png(crop.rendered())
        #expect(image.pixelsWide == 94)
        #expect(image.pixelsHigh == 102)

        let ink = (0..<image.pixelsHigh).flatMap { y in
            (0..<image.pixelsWide).compactMap { x -> CGPoint? in
                guard let color = image.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB),
                    color.redComponent < 0.4
                else { return nil }
                return CGPoint(x: x, y: y)
            }
        }
        #expect(ink.contains { (70..<94).contains($0.x) && (10..<45).contains($0.y) })
        #expect(ink.contains { (10..<35).contains($0.x) && (45..<80).contains($0.y) })
        #expect(!ink.contains { $0.x < 10 || $0.y < 10 || $0.y >= 80 })
    }

    private func makeBitmap(withDetail: Bool) throws -> ShotBitmap {
        let context = try #require(
            CGContext(
                data: nil, width: 32, height: 32, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(NSColor.red.cgColor)
        if withDetail { context.fill(CGRect(x: 10, y: 16, width: 6, height: 16)) }
        context.fill(CGRect(x: 10, y: 4, width: 6, height: 4))
        return ShotBitmap(image: try #require(context.makeImage()), displaySize: CGSize(width: 32, height: 32))
    }

    private func render(_ view: some View, size: CGSize) throws -> NSBitmapImageRep {
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
        let image = try #require(renderer.cgImage)
        let rep = NSBitmapImageRep(cgImage: image)
        let data = try #require(rep.representation(using: .png, properties: [:]))
        return try #require(NSBitmapImageRep(data: data))
    }

    private func png(_ image: NSImage?) throws -> NSBitmapImageRep {
        let image = try #require(image)
        let data = try #require(ScreenshotManager.pngData(from: image))
        return try #require(NSBitmapImageRep(data: data))
    }

    private func firstMismatch(_ actual: NSBitmapImageRep, _ expected: NSBitmapImageRep) -> CGPoint? {
        for y in 0..<expected.pixelsHigh {
            for x in 0..<expected.pixelsWide {
                if actual.colorAt(x: x, y: y) != expected.colorAt(x: x, y: y) { return CGPoint(x: x, y: y) }
            }
        }
        return nil
    }
}
