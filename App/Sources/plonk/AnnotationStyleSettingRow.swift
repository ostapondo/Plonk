import SwiftUI

struct AnnotationStyleSettingRow: View {
    let kind: Annotation.Kind
    @Binding var width: Int
    var color: Binding<AnnotationColor>? = nil
    @State private var invalidWidth = false

    var body: some View {
        SettingBlock {
            let widthField = AnnotationWidthField(kind: kind, width: $width, invalid: $invalidWidth)
            VStack(alignment: .trailing, spacing: 3) {
                HStack(spacing: 12) {
                    Label {
                        Text(kind.title)
                    } icon: {
                        if kind == .text {
                            Text(.annotationTextGlyph)
                        } else {
                            Image(systemName: kind.symbol)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if let color {
                        AnnotationPalette(selection: color)
                    }
                    HStack(spacing: 4) {
                        widthField.frame(width: 48, height: 22)
                        Text(kind == .mosaic ? .annotationBlockSizeUnit : .annotationWidthUnit)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                if invalidWidth {
                    Text(widthField.rangeMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
    }
}
