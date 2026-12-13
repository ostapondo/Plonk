import AppKit
import SwiftUI
import Testing
@testable import plonk

@MainActor
struct ShotStepLegendTests {
    @Test func badgeUsesTheSameDiameterForOneAndTwoDigitsAndWidensForThree() {
        #expect(StepBadge.badgeWidth(for: 1) == 23)
        #expect(StepBadge.badgeWidth(for: 99) == 23)
        let badge = StepBadge(number: 100, color: .white, center: .zero, scale: 2)
        #expect(badge.bounds.width > 46)
        #expect(badge.bounds.height == 46)
        #expect(badge.bounds.midX == 0)
    }

    @Test func selectionLeavesTheBadgeFillBrightAlongItsEdge() throws {
        let badge = StepBadge(number: 2, color: .red, center: CGPoint(x: 20.5, y: 20.5), scale: 1)
        let renderer = ImageRenderer(content: Canvas { context, _ in
            badge.draw(in: context)
            badge.drawSelection(in: context)
        }.frame(width: 41, height: 41))
        renderer.scale = 1
        let image = NSBitmapImageRep(cgImage: try #require(renderer.cgImage))

        let badgeEdge = try color(image, x: 9, y: 20)
        #expect(badgeEdge.redComponent > 0.9 && badgeEdge.greenComponent < 0.5)
        let whiteRing = try color(image, x: 8, y: 20)
        #expect(whiteRing.redComponent > 0.9 && whiteRing.greenComponent > 0.9 && whiteRing.blueComponent > 0.9)
    }

    @Test(arguments: [3, 7, 100])
    func badgeCentersTheVisibleDigits(_ number: Int) throws {
        let badge = StepBadge(number: number, color: .red, center: CGPoint(x: 28, y: 20), scale: 1)
        let renderer = ImageRenderer(content: Canvas { context, _ in
            badge.draw(in: context)
        }.frame(width: 56, height: 40))
        renderer.scale = 4
        let image = NSBitmapImageRep(cgImage: try #require(renderer.cgImage))
        var digits = CGRect.null
        for y in 0..<image.pixelsHigh {
            for x in 0..<image.pixelsWide {
                guard let pixel = image.colorAt(x: x, y: y)?.usingColorSpace(.sRGB),
                      pixel.alphaComponent > 0.9, pixel.greenComponent > 0.9, pixel.blueComponent > 0.9 else { continue }
                digits = digits.union(CGRect(x: x, y: y, width: 1, height: 1))
            }
        }

        try #require(!digits.isNull)
        #expect(abs(digits.midX - badge.center.x * renderer.scale) <= 1)
        #expect(abs(digits.midY - badge.center.y * renderer.scale) <= 1)
    }

    @Test func notesUseNumberOrderAndAppearEvenWhenTheBadgeIsCropped() throws {
        let bitmap = try makeBitmap()
        let viewport = CGRect(x: 0, y: 0, width: 110, height: 75)
        var history = AnnotationHistory()
        history.placeStep(at: CGPoint(x: 10.0 / 256, y: 34.0 / 160), color: .red, captureWidth: 128)
        history.placeStep(at: CGPoint(x: 0.3, y: 0.2), color: .green, captureWidth: 128)
        history.placeStep(at: CGPoint(x: 0.8, y: 0.3), color: .blue, captureWidth: 128)
        let bare = try #require(ShotCrop(bitmap: bitmap, rect: viewport, history: history))
        let before = try pixels(bare.rendered())
        #expect(before.pixelsWide == 110)
        #expect(before.pixelsHigh == 75)
        var third = history.annotations[2]
        third.step?.note = "Long text that wraps beyond the width of the notes column.\nAnother line\nAnd another."
        history.commitText(third)
        var first = history.annotations[0]
        first.step?.note = "One"
        history.commitText(first)

        let crop = try #require(ShotCrop(bitmap: bitmap, rect: viewport, history: history))
        let legend = ShotStepLegend(annotations: Array(crop.history.annotations.reversed()), scale: 2)
        #expect(legend.rows.map(\.badge.number) == [1, 3])
        #expect(legend.rows.map(\.badge.color) == [.red, .blue])
        #expect(legend.rows[1].note.size.height >= 23 * 4)
        let output = try pixels(crop.rendered())
        #expect(output.pixelsWide == 110 + 576)
        #expect(output.pixelsHigh == Int(legend.size.height))
        let editorOutput = try pixels(crop.image.annotated(with: crop.history.annotations,
                                                           pixelViewport: crop.mosaicSource.viewport))
        let outputSize = CGSize(width: output.pixelsWide, height: output.pixelsHigh)
        #expect(try matchesPixels(output, editorOutput, in: outputSize))
        #expect(try matchesPixels(output, before, in: viewport.size))
        let background = try color(output, x: 5, y: output.pixelsHigh - 1)
        #expect(background.redComponent > 0.98 && background.greenComponent > 0.98 && background.blueComponent > 0.98)

        for row in legend.rows {
            let x = 110 + Int(row.badge.bounds.minX) + 6
            let sample = try color(output, x: x, y: Int(row.badge.center.y))
            if row.badge.color == .red {
                #expect(abs(sample.redComponent - 1) < 0.04)
                #expect(abs(sample.greenComponent - 74.0 / 255) < 0.04)
                #expect(abs(sample.blueComponent - 77.0 / 255) < 0.04)
            } else {
                #expect(abs(sample.redComponent) < 0.04)
                #expect(abs(sample.greenComponent - 142.0 / 255) < 0.04)
                #expect(abs(sample.blueComponent - 247.0 / 255) < 0.04)
            }
            let textArea = max(0, Int(row.textOrigin.y))..<min(output.pixelsHigh, Int(row.textOrigin.y) + 45)
            let textInk = textArea.contains { y in
                ((110 + Int(row.textOrigin.x))..<output.pixelsWide).contains { x in
                    guard let pixel = output.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { return false }
                    return pixel.redComponent < 0.3 && pixel.greenComponent < 0.3 && pixel.blueComponent < 0.3
                }
            }
            #expect(textInk)
        }
    }

    @Test func transparentPixelsAndRetinaScaleArePreservedWithNotes() throws {
        let context = try #require(CGContext(data: nil, width: 8, height: 40, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let bitmap = ShotBitmap(image: try #require(context.makeImage()), displaySize: CGSize(width: 4, height: 20))
        let rect = CGRect(x: 0, y: 0, width: 1, height: 40)
        var history = AnnotationHistory()
        history.placeStep(at: CGPoint(x: 10, y: 0.5), color: .blue, captureWidth: 4)
        var mark = try #require(history.annotations.first)
        mark.step?.note = "One"
        history.commitText(mark)
        let crop = try #require(ShotCrop(bitmap: bitmap, rect: rect, history: history))
        let output = try pixels(crop.rendered())
        #expect(output.pixelsWide == 577)
        #expect(try color(output, x: 0, y: 0).alphaComponent == 0)
        #expect(try color(output, x: 0, y: output.pixelsHigh - 1).alphaComponent == 1)
    }

    @Test(arguments: AnnotationColor.allCases)
    func paletteUsesDesignColorsWithReadableDigits(_ swatch: AnnotationColor) throws {
        let hex: [AnnotationColor: UInt32] = [
            .red: 0xff4a4d, .orange: 0xff9349, .yellow: 0xffd64b, .green: 0x1dcf69,
            .blue: 0x008ef7, .purple: 0xdd3ae8, .black: 0x000000, .white: 0xffffff,
        ]
        let value = try #require(hex[swatch])
        let renderer = ImageRenderer(content: Canvas { context, _ in
            StepBadge(number: 99, color: swatch, center: CGPoint(x: 15, y: 15), scale: 1).draw(in: context)
        }.frame(width: 30, height: 30))
        let image = NSBitmapImageRep(cgImage: try #require(renderer.cgImage))
        let fill = try color(image, x: 5, y: 15)
        #expect(abs(fill.redComponent - CGFloat(value >> 16) / 255) < 0.01)
        #expect(abs(fill.greenComponent - CGFloat((value >> 8) & 255) / 255) < 0.01)
        #expect(abs(fill.blueComponent - CGFloat(value & 255) / 255) < 0.01)

        let ink: CGFloat = swatch == .white ? 0 : 1
        let expectedInk = (10..<20).contains { y in
            (9..<21).contains { x in
                guard let pixel = image.colorAt(x: x, y: y) else { return false }
                return [pixel.redComponent, pixel.greenComponent, pixel.blueComponent].allSatisfy { abs($0 - ink) < 0.08 }
            }
        }
        #expect(expectedInk)
    }

    private func makeBitmap() throws -> ShotBitmap {
        let context = try #require(CGContext(data: nil, width: 256, height: 160, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(NSColor(srgbRed: 0.4, green: 0.5, blue: 0.6, alpha: 1).cgColor)
        context.fill(CGRect(x: 0, y: 0, width: 256, height: 160))
        return ShotBitmap(image: try #require(context.makeImage()), displaySize: CGSize(width: 128, height: 80))
    }

    private func pixels(_ image: NSImage?) throws -> NSBitmapImageRep {
        let image = try #require(image)
        let data = try #require(ScreenshotManager.pngData(from: image))
        return try #require(NSBitmapImageRep(data: data))
    }

    private func matchesPixels(_ first: NSBitmapImageRep, _ second: NSBitmapImageRep, in size: CGSize) throws -> Bool {
        let left = try #require(first.bitmapData)
        let right = try #require(second.bitmapData)
        guard first.bitsPerPixel == second.bitsPerPixel,
              [first, second].allSatisfy({ $0.pixelsWide >= Int(size.width) && $0.pixelsHigh >= Int(size.height) })
        else { return false }
        let length = Int(size.width) * first.bitsPerPixel / 8
        return (0..<Int(size.height)).allSatisfy { y in
            let a = left.advanced(by: y * first.bytesPerRow)
            let b = right.advanced(by: y * second.bytesPerRow)
            return (0..<length).allSatisfy { abs(Int(a[$0]) - Int(b[$0])) <= 1 }
        }
    }

    private func color(_ image: NSBitmapImageRep, x: Int, y: Int) throws -> NSColor {
        try #require(image.colorAt(x: x, y: y))
    }
}
