import SwiftUI

/// A line to type a workspace's name into: sunk like the board's, with the
/// accent round it while the keyboard is in it.
struct WorkspaceField: View {
    @Binding var text: String
    let onSubmit: () -> Void
    @FocusState private var focused: Bool

    var body: some View {
        TextField(text: $text, prompt: Text(.workspacesName).foregroundStyle(Ink.tertiary)) { Text(.workspacesName) }
            .textFieldStyle(.plain)
            .labelsHidden()
            .font(.system(size: 13))
            .focused($focused)
            .onSubmit(onSubmit)
            .padding(.horizontal, 12)
            .frame(height: 32)
            .well()
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(focused ? Ink.accent : .clear)
                    .allowsHitTesting(false)
            )
            .contentShape(Rectangle())
            .onTapGesture { focused = true }
    }
}
