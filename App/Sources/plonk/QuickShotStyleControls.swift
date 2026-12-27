import SwiftUI

struct QuickShotStyleControls: View {
    let kind: Annotation.Kind
    @ObservedObject var annotation: ShotAnnotationState
    @ObservedObject var marks: ShotMarkup
    let viewWidth: CGFloat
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
        return marks.strokeStyle(kind, in: annotation, viewWidth: viewWidth)
    }

    private var onColorSelected: (() -> Void)? {
        kind == .text ? { marks.input.restoreFocus() } : nil
    }

    var sizeDial: AnnotationSizeControl {
        let value =
            kind == .stepNumber ? marks.stepDiameter(annotation) : style?.width ?? marks.mosaicSize(in: annotation)
        return AnnotationSizeControl(
            value: value,
            kind: kind, hovering: $sizeHovered
        ) { editing in
            marks.sizeEditingChanged(editing, kind: kind)
            if !editing, kind == .stepNumber { marks.input.restoreFocus() }
        }
    }

    var body: some View {
        let step = kind == .stepNumber
        let color = step ? marks.stepColor(annotation) : style?.color
        HStack(spacing: Self.gap) {
            sizeDial
            if let color {
                Rectangle().fill(Self.edge).frame(width: Self.dividerWidth, height: 18)
                    .accessibilityHidden(true)
                AnnotationPalette(
                    selection: color, layout: Self.paletteLayout, darkSurface: true,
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
