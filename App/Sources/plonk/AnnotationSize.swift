import Foundation

enum AnnotationSize {
    case stroke(ClosedRange<Int>)
    case mosaicBlock
    case font

    var range: ClosedRange<Int> {
        switch self {
        case .stroke(let range): range
        case .mosaicBlock: 4...64
        case .font: 8...144
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .stroke: .shotEditorWidth
        case .mosaicBlock: .mosaicBlockSize
        case .font: .annotationFontSize
        }
    }

    var sliderTitle: LocalizedStringResource {
        if case .mosaicBlock = self { return .shotEditorIntensity }
        return title
    }

    var unit: LocalizedStringResource {
        if case .mosaicBlock = self { return .annotationBlockSizeUnit }
        return .annotationWidthUnit
    }

    func valueLabel(_ value: Int) -> LocalizedStringResource {
        if case .mosaicBlock = self { return .mosaicBlockSizeValue(value) }
        return .annotationWidthValue(value)
    }

    var rangeMessage: LocalizedStringResource {
        let range = range
        switch self {
        case .stroke: return .annotationWidthRange(range.lowerBound, range.upperBound)
        case .mosaicBlock: return .mosaicBlockSizeRange(range.lowerBound, range.upperBound)
        case .font: return .annotationFontSizeRange(range.lowerBound, range.upperBound)
        }
    }

    var usesLinearSlider: Bool {
        if case .stroke = self { return false }
        return true
    }

    var normalizesFieldDraft: Bool {
        if case .mosaicBlock = self { return false }
        return true
    }

    var commitsOnBlur: Bool {
        if case .font = self { return false }
        return true
    }

    var keepsInvalidReturnDraft: Bool {
        if case .stroke = self { return false }
        return true
    }
}
