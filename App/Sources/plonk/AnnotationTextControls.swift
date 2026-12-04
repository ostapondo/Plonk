import SwiftUI

struct AnnotationTextControls: View {
    @Binding var style: AnnotationStyle
    var onFinishControl: (() -> Void)?
    @State private var invalid = false

    var body: some View {
        let size = AnnotationWidthField(kind: .text, width: $style.width, invalid: $invalid,
                                        onConfirm: onFinishControl)
        HStack(spacing: 8) {
            AnnotationPalette(selection: $style.color, onSelect: onFinishControl)
            VStack(alignment: .trailing, spacing: 1) {
                HStack(spacing: 4) {
                    Text(.annotationFontSize)
                    size.frame(width: 38, height: 22)
                    Text(.annotationFontSizeUnit)
                }
                if invalid {
                    Text(size.rangeMessage)
                        .font(.system(size: 10))
                        .foregroundStyle(.red)
                        .fixedSize()
                }
            }
            .font(.caption)
        }
        .fixedSize()
    }
}
