import AppKit
import SwiftUI
import Testing

@testable import plonk

@MainActor
struct AnnotationSizeSliderTests {
    @Test(arguments: Annotation.Kind.styleOrder)
    func sliderPositionsRoundTripSourcePixelWidths(_ tool: Annotation.Kind) {
        let range = tool.widthRange
        for width in [range.lowerBound, 20, 100, 102, range.upperBound] {
            let position = AnnotationSizeSlider.position(for: width, kind: tool)
            #expect(AnnotationSizeSlider.value(at: position, kind: tool) == width)
        }
    }

    @Test(arguments: [Annotation.Kind.mosaic, .text, .stepNumber])
    func linearSlidersRoundAndClampSize(kind: Annotation.Kind) {
        let range = kind.widthRange
        for size in range {
            let position = AnnotationSizeSlider.position(for: size, kind: kind)
            #expect(position == Double(size))
            #expect(AnnotationSizeSlider.value(at: position, kind: kind) == size)
        }
        #expect(AnnotationSizeSlider.value(at: 15.7, kind: kind) == 16)
        #expect(AnnotationSizeSlider.value(at: 3, kind: kind) == range.lowerBound)
        #expect(AnnotationSizeSlider.value(at: 145, kind: kind) == range.upperBound)
    }

    @Test func draggingTheFontSizePreviewsEveryValueAndCommitsOneChange() throws {
        _ = NSApplication.shared
        let session = ShotAnnotationState(defaults: .init())
        let frame = CGRect(x: 0, y: 0, width: 400, height: 300)
        let anchor = CGPoint(x: 0.25, y: 0.25)
        let original = Annotation.text(
            at: anchor, content: "Text", style: session.styles.text, captureWidth: frame.width)
        var interaction = AnnotationInteraction()
        interaction.commitText(original)
        let marks = ShotMarkup(history: interaction.history)
        #expect(
            marks.clickText(
                at: CGPoint(x: 102, y: 77), count: 1, image: frame, clip: frame,
                captureWidth: frame.width, session: session))
        let style = marks.textStyle(session)

        marks.sizeEditingChanged(true, kind: .text)
        for size in [8, 36, 144] {
            style.wrappedValue.width = size
            #expect(marks.preview.resolved().first?.text?.fontSize == size)
            #expect(marks.history.annotations == [original])
        }
        marks.sizeEditingChanged(false, kind: .text)

        #expect(marks.history.annotations.first?.text?.fontSize == 144)
        marks.stepHistory(redo: false)
        #expect(marks.preview.resolved() == [original])
        marks.stepHistory(redo: true)
        #expect(marks.preview.resolved().first?.text?.fontSize == 144)
    }

    @Test(arguments: [36, 24])
    func quickActionsDialCommitsOnlyTheFinalSize(finalSize: Int) {
        let session = ShotAnnotationState(defaults: .init())
        let frame = CGRect(x: 0, y: 0, width: 400, height: 300)
        let original = Annotation.text(
            at: .zero, content: "Text", style: session.styles.text, captureWidth: frame.width)
        var interaction = AnnotationInteraction()
        interaction.commitText(original)
        interaction.commitText(
            .text(
                at: CGPoint(x: 0.5, y: 0.5), content: "Later",
                style: session.styles.text, captureWidth: frame.width))
        interaction.undo()
        let marks = ShotMarkup(history: interaction.history)
        #expect(
            marks.clickText(
                at: CGPoint(x: 2, y: 2), count: 1, image: frame, clip: frame,
                captureWidth: frame.width, session: session))
        let dial = QuickShotStyleControls(
            kind: .text, annotation: session, marks: marks, viewWidth: frame.width,
            sizeHovered: .constant(false)
        ).sizeDial

        dial.onEditingChanged(true)
        dial.value = 30
        #expect(marks.preview.resolved().first?.text?.fontSize == 30)
        #expect(marks.history.annotations == [original])
        dial.value = finalSize
        dial.onEditingChanged(false)

        #expect(marks.history.annotations.first?.text?.fontSize == finalSize)
        #expect(marks.canRedo == (finalSize == 24))
        if finalSize == 24 {
            marks.stepHistory(redo: true)
            #expect(marks.history.annotations.map { $0.text?.content } == ["Text", "Later"])
        } else {
            marks.stepHistory(redo: false)
            #expect(marks.preview.resolved() == [original])
        }
    }
}
