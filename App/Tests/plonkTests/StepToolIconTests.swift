import AppKit
import Testing

@testable import plonk

@MainActor
struct StepToolIconTests {
    @Test func firstNumberUsesTheBundledFigmaTemplate() throws {
        let source = try #require(
            Localization.bundle.url(forResource: "Number", withExtension: "svg", subdirectory: "icon"))
        let original = try #require(NSImage(contentsOf: source))
        let icon = try #require(StepToolIcon(number: 1).templateImage())
        #expect(icon.isTemplate)
        #expect(icon.size == CGSize(width: 24, height: 24))
        let originalPixels = try #require(original.tiffRepresentation)
        #expect(icon.tiffRepresentation == originalPixels)
    }

    @Test func laterNumbersKeepASolidBadgeWithDistinctCutoutDigits() throws {
        let second = try render(2)
        let hundredth = try render(100)

        for icon in [second, hundredth] {
            let center = icon.pixelsWide / 2
            #expect(icon.colorAt(x: 0, y: 0)?.alphaComponent == 0)
            #expect(icon.colorAt(x: center, y: center - 12)?.alphaComponent == 1)
            let hasCutout = ((center - 8)...(center + 8)).contains { x in
                ((center - 8)...(center + 8)).contains { y in
                    (icon.colorAt(x: x, y: y)?.alphaComponent ?? 1) < 0.2
                }
            }
            #expect(hasCutout)
        }

        let hasDifferentDigits = (14..<34).contains { y in
            (14..<34).contains { x in
                second.colorAt(x: x, y: y)?.alphaComponent != hundredth.colorAt(x: x, y: y)?.alphaComponent
            }
        }
        #expect(hasDifferentDigits)
    }

    private func render(_ number: Int) throws -> NSBitmapImageRep {
        let image = try #require(StepToolIcon(number: number).templateImage())
        #expect(image.isTemplate)
        #expect(image.size == CGSize(width: 24, height: 24))
        let data = try #require(image.tiffRepresentation)
        let bitmap = try #require(NSBitmapImageRep(data: data))
        try #require(bitmap.pixelsWide == 48 && bitmap.pixelsHigh == 48)
        return bitmap
    }
}
