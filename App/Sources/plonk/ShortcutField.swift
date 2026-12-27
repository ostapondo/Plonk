import SwiftUI

/// The keys an action is on, which are also the button that changes them: a
/// click records the next press, Escape leaves it, Delete clears it.
struct ShortcutField: View {
    /// The action's name, for VoiceOver.
    let title: String
    let parts: [String]
    /// The same keys in one string.
    let display: String
    let isRecording: Bool
    let onStart: () -> Void
    let onFinish: (Hotkey?) -> Void
    let onClear: () -> Void
    @State private var hovered = false

    var body: some View {
        Group {
            if isRecording {
                Text(.shortcutPressKeys)
                    .font(.system(size: 12))
                    .foregroundStyle(Ink.text)
                    .fixedSize()
                    .padding(.horizontal, 6)
                    .frame(height: 20)
            } else {
                KeyCaps(parts: parts, showsNone: true)
            }
        }
        // The hover and the recording ring reach past the caps, so the caps
        // themselves stay on the row's right edge.
        .background(shape.fill(hovered || isRecording ? Ink.control : .clear).padding(-4))
        .overlay(shape.strokeBorder(isRecording ? Ink.accent : .clear, lineWidth: 1.5).padding(-4))
        .overlay(
            Recorder(
                title: title, display: display, isRecording: isRecording,
                onStart: onStart, onFinish: onFinish, onClear: onClear)
        )
        .onHover { hovered = $0 }
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 7, style: .continuous) }
}

private struct Recorder: NSViewRepresentable {
    let title: String
    let display: String
    let isRecording: Bool
    let onStart: () -> Void
    let onFinish: (Hotkey?) -> Void
    let onClear: () -> Void

    func makeNSView(context: Context) -> RecorderView { RecorderView() }

    func updateNSView(_ view: RecorderView, context: Context) {
        view.onStart = onStart
        view.onFinish = onFinish
        view.onClear = onClear
        view.isEnabled = context.environment.isEnabled
        view.apply(title: title, display: display, recording: isRecording)
    }
}
