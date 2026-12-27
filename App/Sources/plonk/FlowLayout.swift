import SwiftUI

/// Children side by side, going on to a new line when the width runs out, so a
/// row of buttons wraps instead of squeezing its labels.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    /// Which edge a line that is not full keeps to.
    var trailing = false

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let lines = lines(of: subviews.map { $0.sizeThatFits(.unspecified) }, within: proposal.width ?? .infinity)
        return CGSize(
            width: lines.map(\.width).max() ?? 0,
            height: lines.map(\.height).reduce(0, +) + spacing * CGFloat(max(lines.count - 1, 0)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        var y = bounds.minY
        for line in lines(of: sizes, within: bounds.width) {
            var x = trailing ? bounds.maxX - line.width : bounds.minX
            for index in line.items {
                subviews[index].place(
                    at: CGPoint(x: x, y: y + (line.height - sizes[index].height) / 2), proposal: .unspecified)
                x += sizes[index].width + spacing
            }
            y += line.height + spacing
        }
    }

    struct Line: Equatable {
        var items: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    /// Which children go on which line. A child wider than the whole width
    /// gets a line to itself.
    func lines(of sizes: [CGSize], within width: CGFloat) -> [Line] {
        var lines: [Line] = []
        for (index, size) in sizes.enumerated() {
            // Half a point of slack: a width handed back by our own
            // measurement must not wrap on rounding.
            if let last = lines.last, last.width + spacing + size.width <= width + 0.5 {
                lines[lines.count - 1].width += spacing + size.width
            } else {
                lines.append(Line(width: size.width))
            }
            lines[lines.count - 1].items.append(index)
            lines[lines.count - 1].height = max(lines[lines.count - 1].height, size.height)
        }
        return lines
    }
}
