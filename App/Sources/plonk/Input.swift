import SwiftUI

struct Input<Trailing: View>: View {
    let title: LocalizedStringResource
    let text: String
    let width: CGFloat
    var unit: LocalizedStringResource?
    var error: LocalizedStringResource?
    /// Without a border until the pointer is on it.
    var quiet = false
    var revision = 0
    var handlesVerticalArrows = false
    var normalize: (String) -> String? = { $0 }
    let onEvent: (InputField.Event) -> Void
    @ViewBuilder var trailing: Trailing

    @State private var hovered = false

    var body: some View {
        VStack(alignment: .trailing, spacing: 3) {
            HStack(spacing: InputField.gap(before: unit.map { String(localized: $0) })) {
                NativeInput(input: self)
                    .frame(width: width, height: 22)
                    .background(shape.fill(quiet ? .clear : Ink.well))
                    .overlay(shape.strokeBorder(!quiet || hovered ? Ink.line : .clear).allowsHitTesting(false))
                    .onHover { hovered = $0 }
                trailing.accessibilityHidden(true)
            }
            if let error {
                Text(error)
                    .font(.system(size: 12))
                    .foregroundStyle(Ink.error)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 6, style: .continuous) }

    private struct NativeInput: NSViewRepresentable {
        let input: Input

        func makeNSView(context: Context) -> InputField { InputField() }

        func updateNSView(_ field: InputField, context: Context) {
            field.normalize = input.normalize
            field.onEvent = input.onEvent
            field.handlesVerticalArrows = input.handlesVerticalArrows
            field.configure(
                text: input.text, title: String(localized: input.title),
                unit: input.unit.map { String(localized: $0) }, revision: input.revision)
        }
    }
}
