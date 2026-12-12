import SwiftUI

struct QuickShotStyleControls: View {
    let kind: Annotation.Kind
    @ObservedObject var annotation: ShotAnnotationState
    @ObservedObject var marks: ShotMarkup
    @Binding var sizeHovered: Bool

    private static let paletteLayout = AnnotationPalette.Layout.doubleRow
    private static let gap: CGFloat = 8
    private static let leading: CGFloat = 10
    private static let trailing: CGFloat = 13
    private static let dividerWidth: CGFloat = 1
    static let size: CGSize = size(for: .rectangle)
    static let helpHeight: CGFloat = 38
    static let helpWidth: CGFloat = 260
    private static let surface = Color(red: 45 / 255, green: 49 / 255, blue: 55 / 255)
    private static let edge = Color.white.opacity(33 / 255)

    static func size(for kind: Annotation.Kind) -> CGSize {
        let operationWidth = leading + AnnotationSizeControl.size.width + trailing
        let paletteWidth = kind == .mosaic ? 0 : dividerWidth + 2 * gap + paletteLayout.size.width
        return CGSize(width: operationWidth + paletteWidth, height: 46)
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
        let step = kind == .stepNumber
        let color = step ? marks.stepColor(annotation) : style?.color
        HStack(spacing: Self.gap) {
            if step, let color {
                stepPreview(color: color.wrappedValue)
            } else {
                sizeDial
            }
            if let color {
                Rectangle().fill(Self.edge).frame(width: Self.dividerWidth, height: 18)
                    .accessibilityHidden(true)
                AnnotationPalette(selection: color, layout: Self.paletteLayout,
                                  paint: step ? StepBadge.paint : { $0.paint }, darkSurface: true,
                                  onSelect: onColorSelected)
            }
        }
        .padding(.leading, Self.leading)
        .padding(.trailing, Self.trailing)
        .frame(height: Self.size.height)
        .background(Self.surface, in: Capsule())
        .overlay(Capsule().strokeBorder(Self.edge, lineWidth: 1))
        .shadow(color: .black.opacity(0.4), radius: 5, y: 3)
    }

    private func stepPreview(color: AnnotationColor) -> some View {
        let selected = marks.history.annotations.first { $0.id == marks.selectedMark }
        let number = marks.draft?.step?.number ?? selected?.step?.number ?? marks.history.nextStepNumber
        return Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let scale = min(1, size.width / StepBadge.badgeWidth(for: number))
            StepBadge(number: number, color: color, center: center, scale: scale).draw(in: context)
        }
        .frame(width: AnnotationSizeControl.size.width, height: AnnotationSizeControl.size.height)
        .accessibilityHidden(true)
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
