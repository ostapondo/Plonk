import SwiftUI

/// A line to type into: sunk into the page, with the accent round it while the
/// keyboard is in it.
struct LineField: View {
    let title: LocalizedStringResource
    @Binding var text: String
    /// Smaller, inside a dense list or a card.
    var compact = false
    var onSubmit: () -> Void = {}
    /// The keyboard has gone somewhere else.
    var onLeave: () -> Void = {}
    @FocusState private var focused: Bool

    var body: some View {
        TextField(text: $text, prompt: Text(title).foregroundStyle(Ink.tertiary)) { Text(title) }
            .focused($focused)
            .onSubmit(onSubmit)
            .lineField(focused: focused, compact: compact)
            .onTapGesture { focused = true }
            .onChange(of: focused) { _, focused in if !focused { onLeave() } }
    }
}

extension View {
    /// The look of a `LineField`, for a text field whose focus is kept elsewhere.
    func lineField(focused: Bool, compact: Bool = false) -> some View {
        let radius: CGFloat = compact ? 7 : 10
        return textFieldStyle(.plain)
            .labelsHidden()
            .font(.system(size: compact ? 12 : 13))
            .padding(.horizontal, compact ? 8 : 12)
            .frame(height: compact ? 24 : 32)
            .well(radius: radius)
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(focused ? Ink.accent : .clear)
                    .allowsHitTesting(false)
            )
            .contentShape(Rectangle())
    }
}
