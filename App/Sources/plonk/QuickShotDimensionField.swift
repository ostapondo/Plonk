import AppKit

final class QuickShotDimensionField: NSTextField {
    static let badgeFont = NSFont.monospacedDigitSystemFont(ofSize: 14, weight: .semibold)

    var textBaselineFromTop: CGFloat {
        firstBaselineOffsetFromTop + QuickShotDimensionCell.verticalTextInset
    }

    init(title: LocalizedStringResource) {
        super.init(frame: .zero)
        let dimensionCell = QuickShotDimensionCell(textCell: "")
        dimensionCell.usesSingleLineMode = true
        cell = dimensionCell
        isEditable = true
        isSelectable = true
        isBordered = false
        drawsBackground = false
        focusRingType = .none
        font = Self.badgeFont
        textColor = .white
        alignment = .center
        let label = String(localized: title)
        setAccessibilityLabel(label)
        toolTip = label
    }

    required init?(coder: NSCoder) { nil }

    func fittedWidth(maximumLength: Int) -> CGFloat {
        let text = currentEditor().map { String($0.string.prefix(maximumLength)) } ?? stringValue
        let attributes: [NSAttributedString.Key: Any] = [.font: Self.badgeFont]
        return ((text.isEmpty ? "0" : text) as NSString).size(withAttributes: attributes).width.rounded(.up) + 8
    }
}
