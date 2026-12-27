import SwiftUI

struct AnnotationSizeSlider: View {
    @Binding var value: Int
    let kind: Annotation.Kind
    var onEditingChanged: (Bool) -> Void = { _ in }

    var body: some View {
        let size = kind.sizeControl
        let valueLabel = size.valueLabel(value)
        let range = size.range
        let lower = Self.position(for: range.lowerBound, kind: kind)
        let upper = Self.position(for: range.upperBound, kind: kind)
        let position = Binding(
            get: { Self.position(for: value, kind: kind) },
            set: { value = Self.value(at: $0, kind: kind) })
        // A stepped Slider adds tick marks on macOS. Quantize in the binding to keep the shared track.
        let slider = Slider(
            value: position, in: lower...upper, label: { Text(size.sliderTitle) },
            onEditingChanged: onEditingChanged
        )
        .labelsHidden()
        .controlSize(.small)
        .frame(width: 100)
        .accessibilityValue(Text(valueLabel))
        .help(String(localized: valueLabel))

        HStack(spacing: 12) {
            Text(size.sliderTitle)
                .fixedSize()
                .accessibilityHidden(true)
            if size.usesLinearSlider {
                linearKeyboardSteps(slider).accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: adjust(by: 1)
                    case .decrement: adjust(by: -1)
                    @unknown default: break
                    }
                }
            } else {
                slider
            }
            if kind == .mosaic || kind == .regionHighlight {
                Text(valueLabel)
                    .monospacedDigit()
                    .fixedSize()
                    .accessibilityHidden(true)
            }
        }
        .font(.system(size: 12, weight: .medium))
    }

    @ViewBuilder
    private func linearKeyboardSteps(_ slider: some View) -> some View {
        if #available(macOS 14, *) {
            slider.onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow], phases: [.down, .repeat]) {
                press in
                guard press.modifiers.isEmpty else { return .ignored }
                adjust(by: press.key == .leftArrow || press.key == .downArrow ? -1 : 1)
                return .handled
            }
        } else {
            slider
        }
    }

    private func adjust(by amount: Int) {
        value = (value + amount).clamped(to: kind.widthRange)
    }

    // Give common small widths room to adjust while keeping the full pixel range available.
    static func position(for value: Int, kind: Annotation.Kind) -> Double {
        let size = kind.sizeControl
        return size.usesLinearSlider ? Double(value) : log(Double(value) + size.logOffset)
    }

    static func value(at position: Double, kind: Annotation.Kind) -> Int {
        let size = kind.sizeControl
        let value = size.usesLinearSlider ? position : exp(position) - size.logOffset
        let range = kind.widthRange
        return Int(value.rounded().clamped(to: Double(range.lowerBound)...Double(range.upperBound)))
    }
}
