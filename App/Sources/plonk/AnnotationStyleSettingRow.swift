import SwiftUI

struct AnnotationStyleSettingRow: View {
    let kind: Annotation.Kind
    @Binding var width: Int
    let color: Binding<AnnotationColor>?
    @StateObject private var edit: SettingsNumberEdit

    init(kind: Annotation.Kind, width: Binding<Int>, color: Binding<AnnotationColor>? = nil) {
        self.kind = kind
        _width = width
        self.color = color
        _edit = StateObject(wrappedValue: SettingsNumberEdit(NumberInputDraft(
            value: Decimal(width.wrappedValue), minimum: Decimal(kind.widthRange.lowerBound),
            maximum: Decimal(kind.widthRange.upperBound)
        )))
    }

    var body: some View {
        SettingBlock {
            HStack(alignment: .top, spacing: 12) {
                Label { Text(kind.title) } icon: { Image(systemName: kind.symbol) }
                    .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
                if let color {
                    AnnotationPalette(selection: color)
                }
                let unit: LocalizedStringResource = kind == .mosaic || kind == .regionHighlight
                    ? .annotationPixelUnit : .annotationWidthUnit
                SettingsNumberInput(title: kind == .mosaic ? .mosaicBlockSize : .annotationWidthTitle(kind.title),
                                    edit: edit, value: Decimal(width), unit: unit,
                                    allowsStepping: true) { width = NSDecimalNumber(decimal: $0).intValue }
            }
        }
    }
}
