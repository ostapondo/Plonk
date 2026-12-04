import SwiftUI

struct AnnotationSizeSlider: View {
    @Binding var value: Int
    let kind: Annotation.Kind
    var onEditingChanged: (Bool) -> Void = { _ in }

    private var label: LocalizedStringResource {
        switch kind {
        case .mosaic: .shotEditorIntensity
        case .text: .annotationFontSize
        default: .shotEditorWidth
        }
    }

    private var valueLabel: LocalizedStringResource {
        kind == .mosaic ? .mosaicBlockSizeValue(value) : .annotationWidthValue(value)
    }

    var body: some View {
        let range = kind.widthRange
        let lower = Self.position(for: range.lowerBound, kind: kind)
        let upper = Self.position(for: range.upperBound, kind: kind)
        let position = Binding(get: { Self.position(for: value, kind: kind) },
                               set: { value = Self.value(at: $0, kind: kind) })
        // A stepped Slider adds tick marks on macOS. Quantize in the binding to keep the shared track.
        let slider = Slider(value: position, in: lower...upper, label: { Text(label) },
                            onEditingChanged: onEditingChanged)
        .frame(width: 110)
        .accessibilityValue(Text(valueLabel))
        .help(String(localized: valueLabel))

        HStack(spacing: 6) {
            if Self.usesLinearSteps(kind) {
                linearKeyboardSteps(slider).accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: adjust(by: 1)
                    case .decrement: adjust(by: -1)
                    @unknown default: break
                    }
                }
                Text(valueLabel)
                    .monospacedDigit()
                    .fixedSize()
                    .accessibilityHidden(true)
            } else {
                slider
            }
        }
    }

    @ViewBuilder
    private func linearKeyboardSteps(_ slider: some View) -> some View {
        if #available(macOS 14, *) {
            slider.onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow], phases: [.down, .repeat]) { press in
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

    private static func usesLinearSteps(_ kind: Annotation.Kind) -> Bool {
        kind == .mosaic || kind == .text
    }

    // Give common small widths room to adjust while keeping the full pixel range available.
    static func position(for value: Int, kind: Annotation.Kind) -> Double {
        usesLinearSteps(kind) ? Double(value) : log(Double(value))
    }

    static func value(at position: Double, kind: Annotation.Kind) -> Int {
        let value = usesLinearSteps(kind) ? position : exp(position)
        let range = kind.widthRange
        return Int(value.rounded().clamped(to: Double(range.lowerBound)...Double(range.upperBound)))
    }
}
