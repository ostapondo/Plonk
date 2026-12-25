import AppKit
import SwiftUI
import Testing
@testable import plonk

@MainActor
struct AnnotationPaletteTests {
    @Test(arguments: AnnotationPalette.Layout.allCases)
    func colorsKeepTheirOrderInEitherLayout(_ layout: AnnotationPalette.Layout) {
        let rows = layout.rows.map(Array.init)
        let first: [AnnotationColor] = [.red, .orange, .yellow, .green]
        let second: [AnnotationColor] = [.blue, .purple, .black, .white]
        #expect(rows == (layout == .singleRow ? [first + second] : [first, second]))
    }

    @Test(arguments: [AnnotationColor.red, .black, .white])
    func selectedSwatchUsesIdenticalDrawingInBothLayouts(_ color: AnnotationColor) throws {
        let single = try swatch(color, layout: .singleRow)
        let double = try swatch(color, layout: .doubleRow)
        #expect(single == double)
    }

    @Test(arguments: [AnnotationColor.red, .black, .white])
    func selectedSwatchHasAVisibleRing(_ color: AnnotationColor) throws {
        let selected = try swatch(color, selected: color, layout: .singleRow)
        let ordinary = try swatch(color, selected: color == .red ? .blue : .red, layout: .singleRow)
        #expect(selected != ordinary)
    }

    @Test(arguments: AnnotationColor.allCases)
    func quickActionsStepSwatchAndBadgeMatchRectangleSwatch(_ color: AnnotationColor) throws {
        let state = ShotAnnotationState(defaults: .init())
        state.stepColor = color
        state.styles.rectangle.color = color

        func renderPanel(_ kind: Annotation.Kind) throws -> NSBitmapImageRep {
            let controls = QuickShotStyleControls(kind: kind, annotation: state, marks: ShotMarkup(),
                                                 viewWidth: 200, sizeHovered: .constant(false))
            return NSBitmapImageRep(cgImage: try #require(ImageRenderer(content: controls).cgImage))
        }
        let panel = try renderPanel(.stepNumber)
        let rectangle = try renderPanel(.rectangle)
        #expect(panel.pixelsWide == 160 && panel.pixelsHigh == 46)
        let stepImage = try #require(panel.representation(using: .png, properties: [:]))
        #expect(stepImage == rectangle.representation(using: .png, properties: [:]))

        let layout = AnnotationPalette.Layout.doubleRow
        let paletteX = panel.pixelsWide - 13 - Int(layout.size.width)
        let paletteY = (panel.pixelsHigh - Int(layout.size.height)) / 2
        let swatchX = paletteX + color.index % layout.rawValue * 22 + 8
        let swatchY = paletteY + color.index / layout.rawValue * 20 + 8
        let swatch = try #require(panel.colorAt(x: swatchX, y: swatchY)?.usingColorSpace(.sRGB))

        let badge = Canvas { context, _ in
            StepBadge(number: 99, color: color, center: CGPoint(x: 15, y: 15), scale: 1).draw(in: context)
        }.frame(width: 30, height: 30)
        let badgeBitmap = NSBitmapImageRep(cgImage: try #require(ImageRenderer(content: badge).cgImage))
        let fill = try #require(badgeBitmap.colorAt(x: 5, y: 15)?.usingColorSpace(.sRGB))

        #expect(abs(swatch.redComponent - fill.redComponent) < 0.01)
        #expect(abs(swatch.greenComponent - fill.greenComponent) < 0.01)
        #expect(abs(swatch.blueComponent - fill.blueComponent) < 0.01)
    }

    private func swatch(_ color: AnnotationColor, selected: AnnotationColor? = nil,
                        layout: AnnotationPalette.Layout) throws -> [NSColor] {
        let view = AnnotationPalette(selection: .constant(selected ?? color), layout: layout)
            .environment(\.colorScheme, .dark)
        let renderer = ImageRenderer(content: view)
        let image = try #require(renderer.cgImage)
        let bitmap = NSBitmapImageRep(cgImage: image)
        #expect(bitmap.pixelsWide == Int(layout.size.width))
        #expect(bitmap.pixelsHigh == Int(layout.size.height))
        let row = color.index / layout.rawValue
        let column = color.index % layout.rawValue
        let origin = CGPoint(x: column * 22, y: row * 20)
        return try (0..<17).map { offset in
            try #require(bitmap.colorAt(x: Int(origin.x) + offset, y: Int(origin.y) + 8))
        }
    }
}
