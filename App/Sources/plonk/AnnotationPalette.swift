import SwiftUI

struct AnnotationPalette: View {
    enum Layout: CaseIterable {
        case singleRow
        case compactRow
        case doubleRow

        private var columns: Int { self == .doubleRow ? 4 : 8 }
        var columnGap: CGFloat { self == .compactRow ? 4 : 5 }

        var rows: [ArraySlice<AnnotationColor>] {
            let colors = AnnotationColor.allCases
            return stride(from: 0, to: colors.count, by: columns).map { start in
                colors[start..<min(start + columns, colors.count)]
            }
        }

        var size: CGSize {
            let columns = CGFloat(self.columns)
            let rowCount = CGFloat(rows.count)
            return CGSize(width: columns * AnnotationPalette.diameter + (columns - 1) * columnGap,
                          height: rowCount * AnnotationPalette.diameter + (rowCount - 1) * AnnotationPalette.rowGap)
        }
    }

    @Binding var selection: AnnotationColor
    var layout: Layout = .singleRow
    var paint: (AnnotationColor) -> Color = { $0.paint }
    var darkSurface = false
    var onSelect: (() -> Void)?

    private static let diameter: CGFloat = 16
    private static let selectedFillDiameter: CGFloat = 12
    private static let rowGap: CGFloat = 3

    var body: some View {
        VStack(spacing: Self.rowGap) {
            ForEach(layout.rows, id: \.startIndex) { colors in
                row(colors)
            }
        }
        .fixedSize()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(.annotationColors))
    }

    private func row(_ colors: ArraySlice<AnnotationColor>) -> some View {
        HStack(spacing: layout.columnGap) {
            ForEach(colors, id: \.self) { color in
                let selected = color == selection
                Button {
                    if !selected { selection = color }
                    onSelect?()
                } label: {
                    swatch(color, selected: selected)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(color.title))
                .accessibilityAddTraits(selected ? .isSelected : [])
                .help(String(localized: color.title))
            }
        }
    }

    private func swatch(_ color: AnnotationColor, selected: Bool) -> some View {
        let inset = selected ? (Self.diameter - Self.selectedFillDiameter) / 2 : 0
        let edge: Color = darkSurface ? .white : .primary
        var strokes = [AnnotationCircle.Stroke(color: edge.opacity(0.24), width: 0.5, inset: inset)]
        if selected {
            strokes.append(.init(color: .white.opacity(0.9), width: 1.5))
            if !darkSurface { strokes.append(.init(color: .black.opacity(0.45), width: 0.5)) }
        }
        return AnnotationCircle(fill: paint(color), fillInset: inset, strokes: strokes)
            .frame(width: Self.diameter, height: Self.diameter)
            .contentShape(Circle())
    }
}
