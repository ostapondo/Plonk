import SwiftUI

/// The app's switch. It draws the switch alone and reads the toggle's label to
/// VoiceOver, so give the toggle its real name even where a row beside it
/// already says it:
///
///     Toggle(String(localized: .zonesDragToSnap), isOn: $on).toggleStyle(.ink)
struct InkToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Switch(configuration: configuration)
    }

    private struct Switch: View {
        let configuration: ToggleStyleConfiguration
        @Environment(\.isEnabled) private var enabled
        @Environment(\.accessibilityReduceMotion) private var still

        var body: some View {
            Button {
                configuration.isOn.toggle()
            } label: {
                Capsule(style: .circular)
                    .fill(configuration.isOn ? Ink.accent : Ink.switchOff)
                    .frame(width: 34, height: 20)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle()
                            .fill(configuration.isOn ? Ink.onProminent : Ink.knobOff)
                            .padding(2)
                    }
                    .contentShape([.interaction, .focusEffect], Capsule(style: .circular))
            }
            .buttonStyle(.plain)
            .opacity(enabled ? 1 : 0.4)
            .animation(still ? nil : .easeOut(duration: 0.15), value: configuration.isOn)
            .accessibilityRepresentation {
                Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.switch)
            }
        }
    }
}

extension ToggleStyle where Self == InkToggleStyle {
    static var ink: InkToggleStyle { InkToggleStyle() }
}
