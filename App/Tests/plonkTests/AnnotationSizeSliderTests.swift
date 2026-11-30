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

    @Test func mosaicStrengthUsesLinearPixelStepsAndClampsToItsRange() {
        for size in Annotation.Kind.mosaic.widthRange {
            let position = AnnotationSizeSlider.position(for: size, kind: .mosaic)
            #expect(position == Double(size))
            #expect(AnnotationSizeSlider.value(at: position, kind: .mosaic) == size)
        }
        #expect(AnnotationSizeSlider.value(at: 15.7, kind: .mosaic) == 16)
        #expect(AnnotationSizeSlider.value(at: 3, kind: .mosaic) == 4)
        #expect(AnnotationSizeSlider.value(at: 65, kind: .mosaic) == 64)
    }
}
