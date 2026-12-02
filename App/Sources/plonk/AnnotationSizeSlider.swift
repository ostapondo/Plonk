import SwiftUI

struct AnnotationSizeSlider: View {
    @Binding var value: Int
    let kind: Annotation.Kind

    private var valueLabel: LocalizedStringResource {
        kind.sizeValueLabel(value)
    }

    var body: some View {
        let range = kind.widthRange
        let lower = Self.position(for: range.lowerBound, kind: kind)
        let upper = Self.position(for: range.upperBound, kind: kind)
        let position = Binding(get: { Self.position(for: value, kind: kind) },
                               set: { value = Self.value(at: $0, kind: kind) })
        // A stepped Slider adds tick marks on macOS. Quantize in the binding to keep the shared track.
        let slider = Slider(value: position, in: lower...upper) {
            Text(kind == .mosaic ? .shotEditorIntensity : .shotEditorWidth)
        }
        .frame(width: 110)
        .accessibilityValue(Text(valueLabel))
        .help(String(localized: valueLabel))

        HStack(spacing: 6) {
            if kind == .mosaic {
                mosaicKeyboardSteps(slider).accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: adjustMosaic(by: 1)
                    case .decrement: adjustMosaic(by: -1)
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
    }

    @ViewBuilder
    private func mosaicKeyboardSteps(_ slider: some View) -> some View {
        if #available(macOS 14, *) {
            slider.onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow], phases: [.down, .repeat]) { press in
                guard press.modifiers.isEmpty else { return .ignored }
                adjustMosaic(by: press.key == .leftArrow || press.key == .downArrow ? -1 : 1)
                return .handled
            }
        } else {
            slider
        }
    }

    private func adjustMosaic(by amount: Int) {
        value = (value + amount).clamped(to: kind.widthRange)
    }

    // Give common small widths room to adjust while keeping the full pixel range available.
    static func position(for value: Int, kind: Annotation.Kind) -> Double {
        // Offset the logarithm for the tool whose width can be zero.
        let offset = kind == .regionHighlight ? 1.0 : 0
        return kind == .mosaic ? Double(value) : log(Double(value) + offset)
    }

    static func value(at position: Double, kind: Annotation.Kind) -> Int {
        let offset = kind == .regionHighlight ? 1.0 : 0
        let value = kind == .mosaic ? position : exp(position) - offset
        let range = kind.widthRange
        return Int(value.rounded().clamped(to: Double(range.lowerBound)...Double(range.upperBound)))
    }
}
