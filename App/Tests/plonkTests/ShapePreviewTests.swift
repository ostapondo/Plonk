import SwiftUI
import Testing
@testable import plonk

@MainActor
struct ShapePreviewTests {
    let bounds = CGRect(x: 0, y: 0, width: 128, height: 96)

    private func bitmap() throws -> ShotBitmap {
        let context = try #require(CGContext(data: nil, width: 128, height: 96, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(NSColor.white.cgColor)
        context.fill(bounds)
        context.setFillColor(NSColor.black.cgColor)
        context.fill(CGRect(x: 70, y: 0, width: 4, height: 96))
        return ShotBitmap(image: try #require(context.makeImage()), displaySize: bounds.size)
    }

    private func preview(_ interaction: AnnotationInteraction, source: ShotMosaicSource,
                         selection: ShapeControls.Selection? = nil) throws -> NSBitmapImageRep {
        let image = try #require(bitmap().crop(source.viewport))
        let layer = AnnotatedImage(image: image, preview: .init(annotations: interaction.annotations, live: interaction.live),
                                   selection: selection, pixelViewport: source.viewport, mosaicSource: source)
        let renderer = ImageRenderer(content: layer.frame(width: source.viewport.width, height: source.viewport.height))
        return NSBitmapImageRep(cgImage: try #require(renderer.cgImage))
    }

    @Test func mosaicHandoffResamplesTheOriginalGridAndRetainsTheUpperPatch() throws {
        let bitmap = try bitmap()
        let source = ShotMosaicSource(bitmap: bitmap)
        var interaction = AnnotationInteraction()
        func unit(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            ImageFit.unitPoint(CGPoint(x: x, y: y), in: bounds)
        }
        interaction.beginMosaic(at: unit(16, 16), blockSize: 16)
        interaction.end(at: unit(48, 48), mosaicSource: source)
        interaction.beginMosaic(at: unit(64, 32), blockSize: 4)
        interaction.end(at: unit(96, 64), mosaicSource: source)
        let viewport = CGRect(x: 11, y: 8, width: 96, height: 80)
        let crop = try #require(ShotCrop(bitmap: bitmap, rect: viewport, history: interaction.history))
        interaction = AnnotationInteraction(history: crop.history)
        let original = interaction.annotations
        #expect(interaction.beginEdit(at: CGPoint(x: 21, y: 24), size: viewport.size, viewport: viewport) == true)
        let release = ImageFit.unitPoint(CGPoint(x: 69, y: 24), in: CGRect(origin: .zero, size: viewport.size))
        interaction.drag(to: release)
        let live = try preview(interaction, source: crop.mosaicSource)
        #expect(interaction.annotations == original)
        interaction.end(at: release, mosaicSource: crop.mosaicSource)
        let edited = interaction.annotations
        #expect(edited[0].mosaic?.rect == CGRect(x: 64, y: 16, width: 32, height: 32))
        #expect(edited[0].mosaicBlockSize == 16)
        #expect(edited[1] == original[1])
        let committed = try preview(interaction, source: crop.mosaicSource)
        for rep in [live, committed] {
            #expect(try red(rep, x: 55, y: 12) < 0.1)
            #expect(try red(rep, x: 55, y: 30) > 0.9)
            #expect(try red(rep, x: 69, y: 12) > 0.9)
        }
        interaction.undo()
        #expect(interaction.annotations == original)
        interaction.redo()
        #expect(interaction.annotations == edited)
    }

    @Test func movingAPartlyClippedMosaicBackRestoresItsFullSize() throws {
        let source = ShotMosaicSource(bitmap: try bitmap())
        var interaction = AnnotationInteraction()
        interaction.beginMosaic(at: CGPoint(x: 0.25, y: 0.25), blockSize: 8)
        interaction.end(at: CGPoint(x: 0.75, y: 0.75), mosaicSource: source)
        #expect(interaction.beginEdit(at: CGPoint(x: 64, y: 48), size: bounds.size, viewport: bounds) == true)
        interaction.end(at: CGPoint(x: 0.125, y: 0.5), mosaicSource: source)
        #expect(interaction.beginEdit(at: CGPoint(x: 24, y: 48), size: bounds.size, viewport: bounds) == true)
        interaction.end(at: CGPoint(x: 0.5625, y: 0.5), mosaicSource: source)
        #expect(interaction.annotations.first?.mosaic?.rect == CGRect(x: 32, y: 24, width: 64, height: 48))
        #expect(interaction.beginEdit(at: CGPoint(x: 96, y: 48), size: bounds.size, viewport: bounds) == true)
        interaction.end(at: .zero, mosaicSource: source)
        #expect(interaction.annotations.first?.mosaic?.rect == CGRect(x: 0, y: 24, width: 32, height: 48))
    }

    @Test func movingABorderlessHighlightUpdatesTheUnionWhileDragging() throws {
        let source = ShotMosaicSource(bitmap: try bitmap())
        var interaction = AnnotationInteraction()
        for x in [0.125, 0.375] {
            interaction.begin(.regionHighlight, at: CGPoint(x: x, y: 0.25), color: 1, width: 0)
            interaction.end(at: CGPoint(x: x + 0.375, y: 0.75))
        }
        #expect(interaction.beginEdit(at: CGPoint(x: 8, y: 48), size: bounds.size, viewport: bounds) == false)
        #expect(interaction.beginEdit(at: CGPoint(x: 32, y: 48), size: bounds.size, viewport: bounds) == true)
        interaction.drag(to: CGPoint(x: 0.75, y: 0.5))
        let live = try preview(interaction, source: source)
        #expect(try red(live, x: 32, y: 48) < 0.8)
        for x in [55, 90, 110] { #expect(try red(live, x: x, y: 48) > 0.98) }
        interaction.cancel()
        #expect(try red(preview(interaction, source: source), x: 32, y: 48) > 0.98)
    }

    @Test(arguments: [2, 20])
    func handlesStayWhiteWithAColoredRimOnlyInTheSelectedPreview(_ width: Int) throws {
        let bitmap = try bitmap()
        let source = ShotMosaicSource(bitmap: bitmap)
        var interaction = AnnotationInteraction()
        interaction.begin(.line, at: CGPoint(x: 0.25, y: 0.5), color: 0, width: Double(width) / bounds.width)
        interaction.end(at: CGPoint(x: 0.75, y: 0.5))
        let id = try #require(interaction.selectedID)
        let selected = try preview(interaction, source: source, selection: .init(id: id, color: .blue))
        #expect(try red(selected, x: 32, y: 48) > 0.95)
        #expect(try red(selected, x: 37, y: 48) < 0.3)
        let crop = try #require(ShotCrop(bitmap: bitmap, rect: bounds, history: interaction.history))
        let output = try #require(crop.rendered()?.representations.first as? NSBitmapImageRep)
        for x in [32, 37] {
            let color = try #require(output.colorAt(x: x, y: 48)?.usingColorSpace(.sRGB))
            #expect(color.redComponent > 0.8 && color.greenComponent < 0.4)
        }
    }

    private func red(_ rep: NSBitmapImageRep, x: Int, y: Int) throws -> CGFloat {
        try #require(rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB)).redComponent
    }
}
