import Foundation

struct AnnotationStyle: Codable, Equatable {
    var width = 4
    var color: AnnotationColor = .red

    static func draggedWidth(from start: Int, horizontal: CGFloat, vertical: CGFloat,
                             in range: ClosedRange<Int>) -> Int {
        let steps = ((horizontal + vertical) / 4).rounded(.towardZero)
        return Int((CGFloat(start) + steps).clamped(to: CGFloat(range.lowerBound)...CGFloat(range.upperBound)))
    }
}

extension AnnotationStyle {
    enum CodingKeys: String, CodingKey { case width, color }

    init(from decoder: Decoder) throws {
        self = Self.lenient(try decoder.container(keyedBy: CodingKeys.self), over: Self())
    }

    /// Each field that does not read as what it should keeps `fallback`'s value, so a colour a
    /// newer release added or a hand edit costs that one value rather than the config. A
    /// fractional width is rounded, and `Config.clamp` holds it inside the tool's range.
    static func lenient(_ container: KeyedDecodingContainer<CodingKeys>, over fallback: Self) -> Self {
        var style = fallback
        if let width = try? container.decode(Double.self, forKey: .width), width.isFinite {
            style.width = Int(width.rounded().clamped(to: -1_000_000...1_000_000))
        }
        if let name = try? container.decode(String.self, forKey: .color),
           let color = AnnotationColor(rawValue: name.lowercased()) {
            style.color = color
        }
        return style
    }
}

extension Annotation.Kind {
    static let styleOrder: [Self] = [.rectangle, .ellipse, .line, .arrow, .highlight, .pen, .regionHighlight]
    static let quickShotOrder: [Self] = [.rectangle, .ellipse, .line, .arrow, .pen, .highlight, .mosaic, .regionHighlight]

    var widthRange: ClosedRange<Int> {
        switch self {
        case .mosaic: return 4...64
        case .highlight: return 5...9999
        case .regionHighlight: return 0...9999
        default: return 1...9999
        }
    }

    var stylePath: WritableKeyPath<Config, AnnotationStyle>? {
        AnnotationStyles.path(for: self).map { (\Config.shotAnnotationStyles).appending(path: $0) }
    }

    func sizeValueLabel(_ value: Int) -> LocalizedStringResource {
        switch self {
        case .mosaic, .regionHighlight: return .annotationPixelValue(value)
        default: return .annotationWidthValue(value)
        }
    }
}
