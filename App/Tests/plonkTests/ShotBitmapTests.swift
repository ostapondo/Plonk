import AppKit
import Testing

@testable import plonk

struct ShotBitmapTests {
    @Test(arguments: [1, 2]) func cropPreservesPixelsAndLogicalSize(_ scale: Int) throws {
        let rep = try #require(
            NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: 120 * scale, pixelsHigh: 90 * scale,
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        let image = try #require(rep.cgImage)
        let bitmap = ShotBitmap(image: image, displaySize: CGSize(width: 120, height: 90))
        let cropped = try #require(bitmap.crop(CGRect(x: 14, y: 8, width: 60, height: 40)))
        #expect(cropped.size == CGSize(width: 60 / CGFloat(scale), height: 40 / CGFloat(scale)))
        let png = try #require(ScreenshotManager.pngData(from: cropped))
        let output = try #require(NSBitmapImageRep(data: png))
        #expect(output.pixelsWide == 60)
        #expect(output.pixelsHigh == 40)
        #expect(abs(output.size.width - cropped.size.width) < 0.1)
    }

    @Test func windowPNGHasAnOpaqueWhiteBackground() throws {
        let png = try windowPNG()
        let background = sRGBPixel(in: png, x: 0)
        #expect(background == [255, 255, 255, 255])
    }

    @Test func windowPNGBlendsTheShadowOverWhite() throws {
        let png = try windowPNG()
        let shadow = sRGBPixel(in: png, x: 2)
        let gray = shadow[0]
        #expect((1..<255).contains(gray))
        #expect(shadow == [gray, gray, gray, 255])
    }

    @Test func windowPNGKeepsOpaqueWindowContent() throws {
        let png = try windowPNG()
        let content = sRGBPixel(in: png, x: 4)
        #expect(content == [255, 0, 0, 255])
    }

    @Test func whiteCompositionKeepsTheFullNativeBitmapAndPointSize() throws {
        let bitmap = try windowBitmap()
        let image = try #require(bitmap.compositedOnWhite())
        let output = try decodePNG(from: image)
        #expect(image.size == bitmap.displaySize)
        #expect(output.pixelsWide == 8)
        #expect(output.pixelsHigh == 2)
    }

    private func sRGBPixel(in png: NSBitmapImageRep, x: Int) -> [Int] {
        var components = [Int](repeating: 0, count: png.samplesPerPixel)
        png.getPixel(&components, atX: x, y: 0)
        if !png.hasAlpha { components.append(255) }
        return components
    }

    private func windowPNG() throws -> NSBitmapImageRep {
        let bitmap = try windowBitmap()
        let image = try #require(bitmap.compositedOnWhite())
        return try decodePNG(from: image)
    }

    private func decodePNG(from image: NSImage) throws -> NSBitmapImageRep {
        let png = try #require(ScreenshotManager.pngData(from: image))
        return try #require(NSBitmapImageRep(data: png))
    }

    private func windowBitmap() throws -> ShotBitmap {
        let colorSpace = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(
            CGContext(
                data: nil, width: 8, height: 2, bitsPerComponent: 8, bytesPerRow: 0,
                space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.clear(CGRect(x: 0, y: 0, width: 8, height: 2))
        context.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.5))
        context.fill(CGRect(x: 2, y: 0, width: 2, height: 2))
        context.setFillColor(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 4, y: 0, width: 4, height: 2))
        let image = try #require(context.makeImage())
        return ShotBitmap(image: image, displaySize: CGSize(width: 4, height: 1))
    }
}
