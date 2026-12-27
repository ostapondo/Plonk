import SwiftUI

/// The displays, each with the set it is on. Picking one is what the rest of
/// the page is about. Drawn only when there is a choice.
struct ZoneScreenCards: View {
    @ObservedObject var model: AppModel
    @Binding var screen: Int

    var body: some View {
        CardGrid {
            ForEach(0..<model.screenCount, id: \.self) { card($0) }
        }
        .accessibilityElement(children: .contain)
    }

    private func card(_ index: Int) -> some View {
        let chosen = index == screen
        let set = model.displayName(forZoneSet: model.assignedZoneSet(onScreen: index))
        let shape = RoundedRectangle(cornerRadius: Ink.radius, style: .continuous)
        return Button {
            screen = index
        } label: {
            HStack(spacing: 10) {
                picture(index, chosen: chosen).frame(width: 46)
                VStack(alignment: .leading, spacing: 0) {
                    Text(model.screenName(index)).font(.system(size: 13, weight: .medium))
                    Text(set).font(.system(size: 12)).foregroundStyle(Ink.secondary)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .frame(height: 52)
            .background(shape.fill(chosen ? Ink.selected : .clear))
            .overlay(shape.strokeBorder(chosen ? Ink.line : Ink.hairline))
            .contentShape([.interaction, .focusEffect], shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(chosen ? .isSelected : [])
        .help(String(localized: .zoneSetScreenWithSize(index + 1, model.screenDescription(index))))
    }

    private func picture(_ index: Int, chosen: Bool) -> some View {
        let size = ZoneDrawing.fit(model.screenSize(index), in: CGSize(width: 42, height: 30))
        return ZoneThumbnail(
            zones: model.zones(onScreen: index), size: CGSize(width: size.width - 2, height: size.height - 2),
            coloured: chosen, radius: 1
        )
        .padding(1)
        .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Ink.tertiary))
    }
}

/// Cards of one width, as many to a line as leave each room for its name.
private struct CardGrid: Layout {
    private let spacing: CGFloat = 8

    private func card(_ count: Int, in width: CGFloat) -> (columns: Int, width: CGFloat) {
        let columns = ZoneDrawing.columns(for: count, in: width, minimum: 180, spacing: spacing)
        return (columns, min((width - spacing * CGFloat(columns - 1)) / CGFloat(columns), 240))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        // Asked for as much as there is, a layout has to name a size.
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 500
        let card = card(subviews.count, in: width)
        let height = subviews.first?.sizeThatFits(ProposedViewSize(width: card.width, height: nil)).height ?? 0
        let lines = (subviews.count + card.columns - 1) / card.columns
        return CGSize(width: width, height: CGFloat(lines) * (height + spacing) - spacing)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let card = card(subviews.count, in: bounds.width)
        let proposal = ProposedViewSize(width: card.width, height: nil)
        let height = subviews.first?.sizeThatFits(proposal).height ?? 0
        for (index, subview) in subviews.enumerated() {
            let column = CGFloat(index % card.columns)
            let line = CGFloat(index / card.columns)
            subview.place(
                at: CGPoint(
                    x: bounds.minX + column * (card.width + spacing), y: bounds.minY + line * (height + spacing)),
                proposal: proposal)
        }
    }
}
