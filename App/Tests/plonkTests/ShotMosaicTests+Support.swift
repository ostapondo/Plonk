import AppKit
import SwiftUI
import Testing

@testable import plonk

extension ShotMosaicTests {

    func renderPreview(_ view: some View, size: CGSize) throws -> NSBitmapImageRep {
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
        let pixels = try #require(renderer.cgImage)
        let data = try #require(NSBitmapImageRep(cgImage: pixels).representation(using: .png, properties: [:]))
        return try #require(NSBitmapImageRep(data: data))
    }

    func firstMismatch(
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

    func draw(
        _ interaction: inout AnnotationInteraction, in source: ShotMosaicSource,
        from: (CGFloat, CGFloat), to: (CGFloat, CGFloat), blockSize: Int = 16
    ) {
        interaction.beginMosaic(at: unit(from.0, from.1, in: source.viewport), blockSize: blockSize)
        interaction.end(at: unit(to.0, to.1, in: source.viewport), mosaicSource: source)
    }

    func unit(_ x: CGFloat, _ y: CGFloat, in rect: CGRect) -> CGPoint {
        ImageFit.unitPoint(CGPoint(x: x, y: y), in: rect)
    }

    func bitmap(scale: Int = 1, opacity: CGFloat = 1) throws -> ShotBitmap {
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

    func png(_ image: NSImage?) throws -> NSBitmapImageRep {
        let image = try #require(image)
        let data = try #require(ScreenshotManager.pngData(from: image))
        return try #require(NSBitmapImageRep(data: data))
    }

    func matches(_ rep: NSBitmapImageRep, at pixel: (Int, Int), _ color: NSColor) throws -> Bool {
        let actual = try #require(rep.colorAt(x: pixel.0, y: pixel.1)?.usingColorSpace(.sRGB))
        let expected = try #require(color.usingColorSpace(.sRGB))
        return abs(actual.redComponent - expected.redComponent) < 0.1
            && abs(actual.greenComponent - expected.greenComponent) < 0.1
            && abs(actual.blueComponent - expected.blueComponent) < 0.1
            && actual.alphaComponent > 0.99
    }
}
