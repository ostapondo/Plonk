import SwiftUI

struct QuickShotStyleControls: View {
    let kind: Annotation.Kind
    @ObservedObject var annotation: ShotAnnotationState
    @ObservedObject var marks: ShotMarkup
    @Binding var sizeHovered: Bool

    private static let paletteLayout = AnnotationPalette.Layout.doubleRow
    private static let gap: CGFloat = 9
    private static let leading: CGFloat = 5
    private static let trailing: CGFloat = 13
    private static let dialPadding: CGFloat = 9
    private static let dividerWidth: CGFloat = 1

    static let size = CGSize(
        width: leading + AnnotationSizeControl.size.width + gap + dividerWidth + gap + paletteLayout.size.width + trailing,
        height: max(AnnotationSizeControl.size.height, paletteLayout.size.height) + 9
    )
    static let helpHeight: CGFloat = 38
    static let helpWidth: CGFloat = 260
    static let surface = Color(nsColor: QuickShotToolbar.surface)
    static let edge = Color(nsColor: QuickShotToolbar.edge)

    static func size(for kind: Annotation.Kind) -> CGSize {
        if kind == .stepNumber {
            return CGSize(width: paletteLayout.size.width + 2 * dialPadding, height: size.height)
        }
        guard kind == .mosaic else { return size }
        return CGSize(width: AnnotationSizeControl.size.width + 2 * dialPadding, height: size.height)
    }

    private var style: Binding<AnnotationStyle>? {
        if kind == .text { return marks.textStyle(annotation) }
        return AnnotationStyles.path(for: kind).map { $annotation.styles[dynamicMember: $0] }
    }

    private var onColorSelected: (() -> Void)? {
        kind == .text ? { marks.input.restoreFocus() } : nil
    }

    var sizeDial: AnnotationSizeControl {
        AnnotationSizeControl(value: style?.width ?? $annotation.styles.mosaicBlockSize,
                              kind: kind, hovering: $sizeHovered) { editing in
            if kind == .text { marks.textSizeEditingChanged(editing) }
        }
    }

    var body: some View {
        let style = style
        HStack(spacing: Self.gap) {
            if kind == .stepNumber {
                AnnotationPalette(selection: marks.stepColor(annotation), layout: Self.paletteLayout, paint: StepBadge.paint)
            } else {
                sizeDial
            }
            if let style {
                Rectangle().fill(Self.edge).frame(width: Self.dividerWidth, height: 18)
                AnnotationPalette(selection: style.color, layout: Self.paletteLayout,
                                  onSelect: onColorSelected)
            }
        }
        .padding(.leading, style == nil ? Self.dialPadding : Self.leading)
        .padding(.trailing, style == nil ? Self.dialPadding : Self.trailing)
        .frame(width: Self.size(for: kind).width, height: Self.size.height)
        .background(Self.surface, in: Capsule())
        .overlay(Capsule().strokeBorder(Self.edge, lineWidth: 1))
        .shadow(color: .black.opacity(0.4), radius: 5, y: 3)
    }

    static var sizeHelp: some View {
        Text(.annotationSizeDragHelp)
            .font(.system(size: 11))
            .foregroundStyle(Color(white: 0.92))
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(surface, in: RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(edge, lineWidth: 1))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
