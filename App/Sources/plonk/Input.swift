import SwiftUI

struct Input<Trailing: View>: View {
    let title: LocalizedStringResource
    let text: String
    let width: CGFloat
    var unit: LocalizedStringResource?
    var error: LocalizedStringResource?
    var quiet = false
    var revision = 0
    var handlesVerticalArrows = false
    var normalize: (String) -> String? = { $0 }
    let onEvent: (InputField.Event) -> Void
    @ViewBuilder var trailing: Trailing

    @State private var hovered = false

    var body: some View {
        VStack(alignment: .trailing, spacing: 3) {
            HStack(spacing: 4) {
                NativeInput(input: self)
                    .frame(width: width, height: 22)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(quiet && hovered ? Ink.line : .clear)
                            .allowsHitTesting(false)
                    )
                    .onHover { hovered = $0 }
                trailing.accessibilityHidden(true)
            }
            if let error {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(Ink.error)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private struct NativeInput: NSViewRepresentable {
        let input: Input

        func makeNSView(context: Context) -> InputField { InputField(quiet: input.quiet) }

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
