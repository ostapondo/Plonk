import SwiftUI

struct ShotStepLegend: View {
    private static let width: CGFloat = 288
    private static let leading: CGFloat = 23
    private static let trailing: CGFloat = 26
    private static let inset: CGFloat = 21
    private static let gap: CGFloat = 11
    private static let rowGap: CGFloat = 16

    struct Row {
        let badge: StepBadge
        let note: ShotTextLayout
        let textOrigin: CGPoint
    }

    let rows: [Row]
    let size: CGSize
    private let scale: CGFloat

    init(annotations: [Annotation], scale: CGFloat) {
        self.scale = scale
        let notes = annotations.compactMap { mark -> (step: AnnotationStep, color: AnnotationColor)? in
            guard let step = mark.step, step.note.hasVisibleAnnotationContent else { return nil }
            return (step, AnnotationColor.allCases[mark.colorIndex])
        }.sorted { $0.step.number < $1.step.number }

        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byWordWrapping
        paragraph.minimumLineHeight = StepBadge.diameter
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 16, weight: .medium),
            .foregroundColor: NSColor(srgbRed: 30 / 255, green: 30 / 255, blue: 30 / 255, alpha: 1),
            .paragraphStyle: paragraph,
        ]
        let badgeColumn = notes.map { StepBadge.badgeWidth(for: $0.step.number) }.max() ?? StepBadge.diameter
        let textX = Self.leading + badgeColumn + Self.gap
        var y = Self.inset
        rows = notes.map { step, color in
            let width = StepBadge.badgeWidth(for: step.number)
            let center = CGPoint(x: (Self.leading + width / 2) * scale, y: (y + StepBadge.diameter / 2) * scale)
            let badge = StepBadge(number: step.number, color: color, center: center, scale: scale)
            let layout = ShotTextLayout(step.note, attributes: attributes, width: Self.width - Self.trailing - textX)
            let origin = CGPoint(x: textX * scale, y: y * scale)
            y += max(StepBadge.diameter, ceil(layout.size.height)) + Self.rowGap
            return Row(badge: badge, note: layout, textOrigin: origin)
        }
        size =
            rows.isEmpty
            ? .zero
            : CGSize(width: ceil(Self.width * scale), height: ceil((y - Self.rowGap + Self.inset) * scale))
    }

    var body: some View {
        Canvas { context, _ in
            for row in rows {
                row.badge.draw(in: context)
                row.note.draw(in: context, at: row.textOrigin, scale: scale)
            }
        }
        .frame(width: size.width, height: size.height)
        .overlay {
            RoundedRectangle(cornerRadius: 8 * scale)
                .strokeBorder(Color(red: 226 / 255, green: 228 / 255, blue: 232 / 255), lineWidth: scale)
        }
    }
}
