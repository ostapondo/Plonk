import AppKit
import SwiftUI
import Testing
@testable import plonk

@MainActor
struct AnnotationPaletteTests {
    @Test(arguments: AnnotationPalette.Layout.allCases)
    func colorsKeepTheirOrderInEveryLayout(_ layout: AnnotationPalette.Layout) {
        let rows = layout.rows.map(Array.init)
        let first: [AnnotationColor] = [.red, .orange, .yellow, .green]
        let second: [AnnotationColor] = [.blue, .purple, .black, .white]
        #expect(rows == (layout == .doubleRow ? [first, second] : [first + second]))
    }

    @Test(arguments: [AnnotationColor.red, .black, .white])
    func selectedSwatchUsesIdenticalDrawingInEveryLayout(_ color: AnnotationColor) throws {
        let single = try swatch(color, layout: .singleRow)
        let compact = try swatch(color, layout: .compactRow)
        let double = try swatch(color, layout: .doubleRow)
        #expect(single == compact)
        #expect(single == double)
    }

    @Test(arguments: [AnnotationColor.red, .black, .white])
    func selectedSwatchHasAVisibleRing(_ color: AnnotationColor) throws {
        let selected = try swatch(color, selected: color, layout: .singleRow)
        let ordinary = try swatch(color, selected: color == .red ? .blue : .red, layout: .singleRow)
        #expect(ordinary.allSatisfy { $0.alphaComponent > 0.9 })
        #expect(selected[4..<28].allSatisfy { $0.alphaComponent > 0.9 })
        #expect(selected[3].alphaComponent < 0.2)
        #expect(selected[28].alphaComponent < 0.2)
        #expect(selected[0..<3].allSatisfy { $0.alphaComponent > 0.7 })
        #expect(selected[29..<32].allSatisfy { $0.alphaComponent > 0.7 })
    }

    @Test(arguments: [AnnotationColor.red, .blue])
    func stepStylePanelUsesTheSameSizeDotAndPaletteAsRectangle(_ color: AnnotationColor) throws {
        let state = ShotAnnotationState(defaults: .init())
        state.stepColor = color
        state.styles.rectangle.color = color

        func panel(_ kind: Annotation.Kind) throws -> NSBitmapImageRep {
            let view = QuickShotStyleControls(kind: kind, annotation: state, marks: ShotMarkup(), sizeHovered: .constant(false))
            return NSBitmapImageRep(cgImage: try #require(ImageRenderer(content: view).cgImage))
        }

        let step = try panel(.stepNumber)
        let rectangle = try panel(.rectangle)
        #expect(step.pixelsWide == 156 && step.pixelsHigh == 46)
        let stepImage = try #require(step.representation(using: .png, properties: [:]))
        #expect(stepImage == rectangle.representation(using: .png, properties: [:]))
    }

    private func swatch(_ color: AnnotationColor, selected: AnnotationColor? = nil,
                        layout: AnnotationPalette.Layout) throws -> [NSColor] {
        let view = AnnotationPalette(selection: .constant(selected ?? color), layout: layout, darkSurface: true)
            .environment(\.colorScheme, .dark)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        let image = try #require(renderer.cgImage)
        let bitmap = NSBitmapImageRep(cgImage: image)
        let width: Int
        switch layout {
        case .singleRow: width = 163
        case .compactRow: width = 156
        case .doubleRow: width = 79
        }
        let height = layout == .doubleRow ? 35 : 16
        #expect(layout.size == CGSize(width: width, height: height))
        #expect(bitmap.pixelsWide == width * 2)
        #expect(bitmap.pixelsHigh == height * 2)
        let columns = layout == .doubleRow ? 4 : 8
        let row = color.index / columns
        let column = color.index % columns
        let x = column * (layout == .compactRow ? 40 : 42)
        let y = row * 38 + 16
        return try (0..<32).map { offset in
            try #require(bitmap.colorAt(x: x + offset, y: y))
        }
    }
}
