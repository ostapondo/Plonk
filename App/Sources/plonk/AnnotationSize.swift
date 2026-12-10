import Foundation

enum AnnotationSize {
    case stroke(ClosedRange<Int>)
    /// A region highlight's border, in native image pixels; zero draws no border.
    case regionBorder
    case mosaicBlock
    case font

    var range: ClosedRange<Int> {
        switch self {
        case .stroke(let range): range
        case .regionBorder: 0...9999
        case .mosaicBlock: 4...64
        case .font: 8...144
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .stroke, .regionBorder: .shotEditorWidth
        case .mosaicBlock: .mosaicBlockSize
        case .font: .annotationFontSize
        }
    }

    var sliderTitle: LocalizedStringResource {
        if case .mosaicBlock = self { return .shotEditorIntensity }
        return title
    }

    var unit: LocalizedStringResource {
        switch self {
        case .mosaicBlock, .regionBorder: .annotationPixelUnit
        case .stroke, .font: .annotationWidthUnit
        }
    }

    func valueLabel(_ value: Int) -> LocalizedStringResource {
        switch self {
        case .mosaicBlock, .regionBorder: .annotationPixelValue(value)
        case .stroke, .font: .annotationWidthValue(value)
        }
    }

    var usesLinearSlider: Bool {
        switch self {
        case .stroke, .regionBorder: false
        case .mosaicBlock, .font: true
        }
    }

    /// Offsets the logarithmic slider for a size that can be zero.
    var logOffset: Double { range.lowerBound == 0 ? 1 : 0 }
}
