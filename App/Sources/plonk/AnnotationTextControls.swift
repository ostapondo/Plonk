import SwiftUI

struct AnnotationTextControls: View {
    @Binding var style: AnnotationStyle
    let onSelectColor: () -> Void
    let onSizeEditingChanged: (Bool) -> Void

    var body: some View {
        HStack(spacing: 8) {
            AnnotationPalette(selection: $style.color, onSelect: onSelectColor)
            AnnotationSizeSlider(value: $style.width, kind: .text, onEditingChanged: onSizeEditingChanged)
        }
        .fixedSize()
    }
}
