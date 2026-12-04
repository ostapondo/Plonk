import Foundation

extension LocalizedStringResource {
    static let toolText = Self.key("editor.toolText")
    static let annotationTextGlyph = Self.key("annotation.textGlyph")
    static let annotationFontSize = Self.key("annotation.fontSize")
    static let annotationDefaultStyles = Self.key("annotation.defaultStyles")
    static let annotationColors = Self.key("annotation.colors")
    static let annotationWidthUnit = Self.key("annotation.widthUnit")
    static let annotationBlockSizeUnit = Self.key("annotation.blockSizeUnit")
    static let annotationSizeDragHelp = Self.key("annotation.sizeDragHelp")
    static let mosaicBlockSize = Self.key("annotation.mosaicBlockSize")

    static func annotationFontSizeRange(_ minimum: Int, _ maximum: Int) -> Self {
        Self.key("annotation.fontSizeRange \(minimum) \(maximum)")
    }

    static func mosaicBlockSizeRange(_ minimum: Int, _ maximum: Int) -> Self {
        Self.key("annotation.mosaicBlockSizeRange \(minimum) \(maximum)")
    }

    static func mosaicBlockSizeValue(_ size: Int) -> Self {
        Self.key("annotation.mosaicBlockSizeValue \(size)")
    }

    static func annotationWidthValue(_ width: Int) -> Self {
        Self.key("annotation.widthValue \(width)")
    }

    static func annotationWidthRange(_ minimum: Int, _ maximum: Int) -> Self {
        Self.key("annotation.widthRange \(minimum) \(maximum)")
    }

    static let annotationRed = Self.key("annotation.red")
    static let annotationOrange = Self.key("annotation.orange")
    static let annotationYellow = Self.key("annotation.yellow")
    static let annotationGreen = Self.key("annotation.green")
    static let annotationBlue = Self.key("annotation.blue")
    static let annotationPurple = Self.key("annotation.purple")
    static let annotationBlack = Self.key("annotation.black")
    static let annotationWhite = Self.key("annotation.white")
}
