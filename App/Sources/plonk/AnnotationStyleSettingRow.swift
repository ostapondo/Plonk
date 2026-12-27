import SwiftUI

/// What one tool draws with until it is changed in a shot: its colour, and its
/// size between a minus and a plus.
struct AnnotationStyleSettingRow: View {
    let kind: Annotation.Kind
    @Binding var width: Int
    let color: Binding<AnnotationColor>?
    @StateObject private var edit: SettingsNumberEdit

    init(kind: Annotation.Kind, width: Binding<Int>, color: Binding<AnnotationColor>? = nil) {
        self.kind = kind
        _width = width
        self.color = color
        _edit = StateObject(
            wrappedValue: SettingsNumberEdit(
                NumberInputDraft(
                    value: Decimal(width.wrappedValue), minimum: Decimal(kind.widthRange.lowerBound),
                    maximum: Decimal(kind.widthRange.upperBound)
                )))
    }

    var body: some View {
        VStack(alignment: .trailing, spacing: 3) {
            HStack(spacing: 18) {
                Text(name).frame(maxWidth: .infinity, alignment: .leading)
                if let color {
                    AnnotationPalette(selection: color)
                }
                stepper
            }
            NumberInputMessage(draft: edit.draft, unit: kind.sizeControl.unit)
        }
        .font(.system(size: 13))
        .padding(.vertical, 6)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(name))
    }

    private var stepper: some View {
        HStack(spacing: 0) {
            button("minus", .annotationDecrease(title), by: -1)
                .disabled(edit.draft.value <= Decimal(kind.widthRange.lowerBound))
            SettingsNumberInput(
                title: title, edit: edit, value: Decimal(width), unit: kind.sizeControl.unit,
                allowsStepping: true, width: fieldWidth, showsError: false, commit: commit
            )
            .frame(width: Self.middle, alignment: .leading)
            button("plus", .annotationIncrease(title), by: 1)
                .disabled(edit.draft.value >= Decimal(kind.widthRange.upperBound))
        }
        .frame(height: 28)
        .fixedSize()
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Ink.line).allowsHitTesting(false))
    }

    /// Between the minus and the plus.
    private static let middle: CGFloat = 56

    /// The number is set against the field's trailing edge and the unit follows
    /// it, so the field ends where the two together stand in the middle. It
    /// starts at the minus, which leaves the whole left half to click into.
    private var fieldWidth: CGFloat {
        let unit = String(localized: kind.sizeControl.unit)
        return Self.fieldWidth(
            digits: InputField.width(of: edit.draft.text) + 2 * InputField.inset,
            after: InputField.gap(before: unit) + InputField.width(of: unit), in: Self.middle)
    }

    static func fieldWidth(digits: CGFloat, after: CGFloat, in middle: CGFloat) -> CGFloat {
        min((middle + digits - after) / 2, middle - after)
    }

    private func button(_ symbol: String, _ label: LocalizedStringResource, by amount: Int) -> some View {
        Button {
            edit.step(by: amount, commit: commit)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(Ink.secondary)
                .frame(width: 24, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(Text(label))
    }

    private func commit(_ value: Decimal) { width = NSDecimalNumber(decimal: value).intValue }

    /// The tool's name in sentence case; the editor's own tooltips are not.
    private var name: LocalizedStringResource {
        switch kind {
        case .regionHighlight: .annotationRegionHighlight
        case .stepNumber: .annotationStepNumber
        default: kind.title
        }
    }

    private var title: LocalizedStringResource {
        switch kind.sizeControl {
        case .stroke, .regionBorder: .annotationWidthTitle(kind.title)
        case .mosaicBlock, .font, .stepDiameter: kind.sizeControl.title
        }
    }
}
