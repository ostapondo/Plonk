import SwiftUI

struct ShotEditorButtonStyle: ButtonStyle {
    var prominent = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var enabled
    @Environment(\.isFocused) private var focused

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 4)
        let background = prominent && enabled ? Color.accentColor : Ink.shotEditorButton(scheme, enabled: enabled)
        return configuration.label
            .foregroundStyle(prominent ? Color.white : Color.primary.opacity(enabled ? 0.9 : 0.32))
            .frame(height: 24)
            .background(background, in: shape)
            .overlay {
                if focused {
                    shape.strokeBorder(Ink.shotEditorSurface(scheme), lineWidth: 1)
                    shape.inset(by: -2).strokeBorder(Color.accentColor, lineWidth: 2)
                }
            }
            .opacity(configuration.isPressed ? 0.78 : 1)
            .contentShape(shape)
    }
}
