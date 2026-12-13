import Foundation

extension LocalizedStringResource {
    static let toolStepNumber = Self.key("editor.toolStepNumber")
    static let shotStepNote = Self.key("editor.stepNote")
    static let toolText = Self.key("editor.toolText")
    static let annotationTextGlyph = Self.key("annotation.textGlyph")
    static let annotationFontSize = Self.key("annotation.fontSize")
    static let annotationStepDiameter = Self.key("annotation.stepDiameter")
    static let annotationDefaultStyles = Self.key("annotation.defaultStyles")
    static let annotationColors = Self.key("annotation.colors")
    static let annotationWidthUnit = Self.key("annotation.widthUnit")
    static let annotationPixelUnit = Self.key("annotation.pixelUnit")
    static let annotationSizeDragHelp = Self.key("annotation.sizeDragHelp")
    static let mosaicBlockSize = Self.key("annotation.mosaicBlockSize")

    static func annotationPixelValue(_ size: Int) -> Self {
        Self.key("annotation.pixelValue \(size)")
    }

    static func annotationWidthValue(_ width: Int) -> Self {
        Self.key("annotation.widthValue \(width)")
    }

    static func annotationWidthTitle(_ kind: Self) -> Self {
        let name = String(localized: kind)
        return Self.key("annotation.widthTitle \(name)")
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
