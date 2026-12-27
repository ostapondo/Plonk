import AppKit
import SwiftUI
import Testing

@testable import plonk

@MainActor
struct ShotRegionHighlightTests {
    @Test func configuredStylesKeepRegionHighlightSeparateFromRectangleAndHighlighter() throws {
        var config = try Config.decode(
            Data(
                """
                {"shotAnnotationStyles":{"rectangle":{"width":6,"color":"blue"},"highlight":{"width":30,"color":"green"}}}
                """.utf8))
        #expect(config.shotAnnotationStyles.regionHighlight == AnnotationStyle(width: 0, color: .red))
        #expect(config.shotAnnotationStyles.rectangle == AnnotationStyle(width: 6, color: .blue))
        #expect(config.shotAnnotationStyles.highlight == AnnotationStyle(width: 30, color: .green))
        config.shotAnnotationStyles.regionHighlight.width = -1
        config.clamp()
        #expect(config.shotAnnotationStyles.regionHighlight.width == 0)
        config.shotAnnotationStyles.regionHighlight.width = 10_000
        config.clamp()
        #expect(config.shotAnnotationStyles.regionHighlight.width == 9_999)
        for width in [0, 1, 8, 9_999] {
            let position = AnnotationSizeSlider.position(for: width, kind: .regionHighlight)
            #expect(position.isFinite)
            #expect(AnnotationSizeSlider.value(at: position, kind: .regionHighlight) == width)
        }
    }

    @Test(arguments: [Annotation.Kind.rectangle, .regionHighlight])
    func usesRectangleConstraintAndIgnoresEmptyGestures(_ kind: Annotation.Kind) {
        let size = CGSize(width: 200, height: 100)
        var interaction = AnnotationInteraction()
        let start = CGPoint(x: 0.75, y: 0.75)
        let end = CGPoint(x: 0.5, y: 0.625)
        interaction.begin(kind, at: start, color: 0, width: 0)
        interaction.drag(to: end)
        #expect(interaction.live?.boundingRect(in: size) == CGRect(x: 100, y: 62.5, width: 50, height: 12.5))
        let changed = interaction.updateShiftConstraint(in: size)
        #expect(changed)
        #expect(interaction.live?.boundingRect(in: size) == CGRect(x: 100, y: 25, width: 50, height: 50))
        interaction.end(at: end, constrainedIn: size)
        interaction.begin(kind, at: start, color: 0, width: 0)
        interaction.end(at: CGPoint(x: 0.25, y: start.y))
        #expect(interaction.annotations.count == 1)
        #expect(interaction.live == nil)
    }

    @Test func highlightStyleAfterHandoffIsAnIndependentUndoStep() throws {
        let state = ShotAnnotationState(defaults: .init())
        state.tool = .regionHighlight
        let quick = ShotMarkup()
        state.beginMark(in: &quick.interaction, at: .zero, viewWidth: 200, pixelWidth: 400)
        quick.interaction.end(at: CGPoint(x: 0.25, y: 0.5))
        let context = try #require(
            CGContext(
                data: nil, width: 400, height: 200, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let bitmap = ShotBitmap(image: try #require(context.makeImage()), displaySize: CGSize(width: 200, height: 100))
        let crop = try #require(
            ShotCrop(
                bitmap: bitmap, rect: CGRect(x: 0, y: 0, width: 200, height: 200),
                history: quick.history, selectedID: quick.selectedMark))
        let editor = ShotMarkup(history: crop.history, selectedID: crop.selectedHighlightID)
        let style = try #require(editor.strokeStyle(.regionHighlight, in: state, viewWidth: 100, pixelWidth: 200))
        style.wrappedValue.color = .green
        let recolored = try #require(editor.history.annotations.first)
        #expect(recolored.colorIndex == AnnotationColor.green.index)
        editor.sizeEditingChanged(true, kind: .regionHighlight)
        style.wrappedValue.width = 4
        style.wrappedValue.width = 8
        editor.sizeEditingChanged(false, kind: .regionHighlight)
        let resized = try #require(editor.history.annotations.first)
        #expect(resized.width == 8.0 / 200)
        editor.stepHistory(redo: false)
        #expect(editor.history.annotations == [recolored])
        editor.stepHistory(redo: false)
        #expect(editor.history.annotations == crop.history.annotations)
        editor.stepHistory(redo: true)
        editor.stepHistory(redo: true)
        #expect(editor.history.annotations == [resized])
    }

    @Test func styleEditsFollowTheLatestMarkAndRetainNativePixelWidthAfterCropping() throws {
        let state = ShotAnnotationState(defaults: .init())
        let marks = ShotMarkup()
        state.tool = .regionHighlight
        let binding = try #require(marks.strokeStyle(.regionHighlight, in: state, viewWidth: 200, pixelWidth: 400))
        for (offset, style) in [
            (0.0, AnnotationStyle(width: 4, color: .red)),
            (0.25, AnnotationStyle(width: 8, color: .blue)),
        ] {
            state.beginMark(in: &marks.interaction, at: CGPoint(x: offset, y: 0), viewWidth: 200, pixelWidth: 400)
            marks.interaction.end(at: CGPoint(x: offset + 0.25, y: 0.5))
            binding.wrappedValue = style
        }
        #expect(marks.history.annotations.map { $0.width * 400 } == [4, 8])
        #expect(marks.history.annotations.map(\.colorIndex) == [AnnotationColor.red.index, AnnotationColor.blue.index])

        let cropped = marks.history.rebased(to: CGRect(x: 0.125, y: 0, width: 0.5, height: 1))
        let editor = ShotMarkup(history: cropped, selectedID: marks.selectedMark)
        let style = try #require(editor.strokeStyle(.regionHighlight, in: state, viewWidth: 100, pixelWidth: 200))
        style.wrappedValue = .init(width: 0, color: .green)
        #expect(editor.history.annotations.map { $0.width * 200 } == [4, 0])
        editor.selectTool(.rectangle, in: state)
        editor.selectTool(.regionHighlight, in: state)
        style.wrappedValue = .init(width: 6, color: .purple)
        #expect(editor.history.annotations.map { $0.width * 200 } == [4, 0])
        #expect(editor.history.annotations.last?.colorIndex == AnnotationColor.green.index)
    }

    @Test func undoingLaterTextLeavesTheHighlightEditableUntilItsOwnUndo() throws {
        let marks = ShotMarkup()
        let state = ShotAnnotationState(defaults: .init())
        state.tool = .regionHighlight
        marks.interaction.begin(.regionHighlight, at: .zero, color: 0, width: 0)
        marks.interaction.end(at: CGPoint(x: 0.5, y: 0.5))
        marks.interaction.commitText(
            .text(at: CGPoint(x: 0.75, y: 0.75), content: "note", style: .init(), captureWidth: 400))
        marks.stepHistory(redo: false)
        let style = try #require(marks.strokeStyle(.regionHighlight, in: state, viewWidth: 200, pixelWidth: 400))
        style.wrappedValue = .init(width: 4, color: .blue)
        #expect(marks.history.annotations.map { $0.width * 400 } == [4])
        marks.stepHistory(redo: false)
        marks.stepHistory(redo: false)
        #expect(marks.history.annotations.isEmpty)
        marks.stepHistory(redo: true)
        marks.stepHistory(redo: true)
        style.wrappedValue = .init(width: 8, color: .green)
        #expect(marks.history.annotations.map { $0.width * 400 } == [4])
        #expect(marks.history.annotations.first?.colorIndex == AnnotationColor.blue.index)
    }

    @Test func overlappingDraftAndCommittedRegionsStayBrightAndShadeOnlyOnce() throws {
        let size = CGSize(width: 64, height: 48)
        let bounds = CGRect(origin: .zero, size: size)
        let image = try whiteImage(size: size)
        let first = mark(from: CGPoint(x: 8, y: 8), to: CGPoint(x: 32, y: 32), in: bounds)
        let second = mark(from: CGPoint(x: 24, y: 16), to: CGPoint(x: 48, y: 40), in: bounds)
        let outline = mark(
            from: CGPoint(x: 20, y: 4), to: CGPoint(x: 56, y: 44), in: bounds,
            kind: .rectangle, width: 4)

        let preview = AnnotatedImage(
            image: image, preview: .init(annotations: [first], live: second), pixelViewport: bounds)
        let draft = try render(preview, size: size)
        let output = try #require(image.annotated(with: [first, second], pixelViewport: bounds))
        let png = try #require(output.representations.first as? NSBitmapImageRep)
        let singleOverlay = try render(
            AnnotatedImage(image: image, preview: .init(annotations: []), pixelViewport: bounds)
                .overlay(Color.black.opacity(0.6)), size: size)
        let outside = CGPoint(x: 4, y: 4)
        let expectedShade = try pixel(singleOverlay, at: outside).redComponent
        for bitmap in [draft, png] {
            for point in [CGPoint(x: 12, y: 12), CGPoint(x: 27, y: 20), CGPoint(x: 42, y: 36)] {
                #expect(try pixel(bitmap, at: point).redComponent > 0.98)
            }
            let shade = try pixel(bitmap, at: outside).redComponent
            #expect(abs(shade - expectedShade) < 0.02)
        }

        let withDrawing = try #require(image.annotated(with: [outline, first, second], pixelViewport: bounds))
        let composite = try #require(withDrawing.representations.first as? NSBitmapImageRep)
        let drawn = try pixel(composite, at: CGPoint(x: 56, y: 24))
        #expect(drawn.redComponent > 0.8 && drawn.greenComponent < 0.4)
    }

    @Test(arguments: [true, false])
    func apiRectanglesWithOneZeroDimensionStillDraw(_ horizontal: Bool) throws {
        let size = CGSize(width: 64, height: 48)
        let bounds = CGRect(origin: .zero, size: size)
        let image = try whiteImage(size: size)
        let points =
            horizontal
            ? [["x": 0.25, "y": 0.5], ["x": 0.75, "y": 0.5]]
            : [["x": 0.5, "y": 0.25], ["x": 0.5, "y": 0.75]]
        let rectangle = try #require(Annotation(dict: ["kind": "rectangle", "points": points, "width": 0.0625]))
        let output = try #require(image.annotated(with: [rectangle], pixelViewport: bounds))
        let bitmap = try #require(output.representations.first as? NSBitmapImageRep)
        let stroke = try pixel(bitmap, at: CGPoint(x: 32, y: 24))
        #expect(stroke.redComponent > 0.8 && stroke.greenComponent < 0.4)
    }

    @Test func masksAndBordersClipToTheSelectionAndRespectDrawingOrder() throws {
        let size = CGSize(width: 64, height: 48)
        let bounds = CGRect(origin: .zero, size: size)
        let selection = CGRect(x: 8, y: 8, width: 48, height: 32)
        let image = try whiteImage(size: size)
        let first = mark(from: CGPoint(x: 4, y: 12), to: CGPoint(x: 32, y: 32), in: bounds, width: 4)
        var second = mark(from: CGPoint(x: 24, y: 20), to: CGPoint(x: 48, y: 36), in: bounds, width: 4)
        second.colorIndex = AnnotationColor.blue.index
        let backdrop = QuickShotBackdrop(selection: selection)
        let preview = AnnotationLayer(
            image: Image(nsImage: image), preview: .init(annotations: [first, second]),
            clip: selection, selectionOverlay: backdrop.draw(in:bounds:))
        let bitmap = try render(preview, size: size)
        let firstInsideSecond = try pixel(bitmap, at: CGPoint(x: 32, y: 26))
        #expect(firstInsideSecond.redComponent > 0.8 && firstInsideSecond.greenComponent < 0.4)
        let crossing = try pixel(bitmap, at: CGPoint(x: 32, y: 20))
        #expect(crossing.blueComponent > 0.8 && crossing.redComponent < 0.4)
        let clippedBorder = try pixel(bitmap, at: CGPoint(x: 4, y: 20))
        let outerShade = try pixel(bitmap, at: CGPoint(x: 4, y: 4))
        let innerShade = try pixel(bitmap, at: CGPoint(x: 52, y: 26))
        #expect(clippedBorder == outerShade)
        #expect(abs(innerShade.redComponent - outerShade.redComponent) < 0.02)
    }

    private func render(_ view: some View, size: CGSize) throws -> NSBitmapImageRep {
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
        return NSBitmapImageRep(cgImage: try #require(renderer.cgImage))
    }

    private func whiteImage(size: CGSize) throws -> NSImage {
        let context = try #require(
            CGContext(
                data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(origin: .zero, size: size))
        return NSImage(cgImage: try #require(context.makeImage()), size: size)
    }

    private func mark(
        from start: CGPoint, to end: CGPoint, in bounds: CGRect,
        kind: Annotation.Kind = .regionHighlight, width: CGFloat = 0
    ) -> Annotation {
        Annotation(
            kind: kind, points: [start, end].map { ImageFit.unitPoint($0, in: bounds) },
            colorIndex: AnnotationColor.red.index, width: width / bounds.width)
    }

    private func pixel(_ bitmap: NSBitmapImageRep, at point: CGPoint) throws -> NSColor {
        try #require(bitmap.colorAt(x: Int(point.x), y: Int(point.y))?.usingColorSpace(.sRGB))
    }
}
