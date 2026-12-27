import SwiftUI

/// Two columns side by side where both get room, and one under the other where
/// they do not. Measured on the row itself rather than on the window: the
/// sidebar and the insets have already taken their share.
///
///     Columns { dragging } trailing: { grabMove }
struct Columns<Leading: View, Trailing: View>: View {
    var breakpoint: CGFloat = 500
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    var body: some View {
        ColumnsLayout(breakpoint: breakpoint) {
            VStack(alignment: .leading, spacing: ColumnsLayout.stackSpacing) { leading }
                .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: ColumnsLayout.stackSpacing) { trailing }
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct ColumnsLayout: Layout {
    /// Between sections, whether they share a column or were in two.
    static let stackSpacing: CGFloat = 28
    static let gutter: CGFloat = 40

    let breakpoint: CGFloat

    /// The width each column gets, or nil when they stack.
    func columnWidth(in width: CGFloat) -> CGFloat? {
        width >= breakpoint ? (width - Self.gutter) / 2 : nil
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        // Asked for no width in particular, or for as much as there is, it
        // answers with the narrowest it is happy at.
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? breakpoint
        let column = columnWidth(in: width)
        let heights = subviews.map { $0.sizeThatFits(ProposedViewSize(width: column ?? width, height: nil)).height }
        let height =
            column == nil
            ? heights.reduce(0, +) + Self.stackSpacing * CGFloat(max(heights.count - 1, 0))
            : heights.max() ?? 0
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let column = columnWidth(in: bounds.width)
        var origin = bounds.origin
        for subview in subviews {
            let proposal = ProposedViewSize(width: column ?? bounds.width, height: nil)
            subview.place(at: origin, proposal: proposal)
            if let column {
                origin.x += column + Self.gutter
            } else {
                origin.y += subview.sizeThatFits(proposal).height + Self.stackSpacing
            }
        }
    }
}
