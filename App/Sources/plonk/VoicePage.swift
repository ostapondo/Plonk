import SwiftUI

// Voice: hold a key, say where the window goes. Recognition runs on this Mac.

struct VoicePage: View {
    @ObservedObject var model: AppModel

    var body: some View {
        PageShell(title: .pageVoice) {
            Columns {
                SettingsSection(
                    title: .voicePushToTalk, help: .voicePushToTalkHelp, notice: .info(.voiceOnThisMac)
                ) {
                    ShortcutRows(model: model, actions: HotkeyAction.owned(by: "voice"))
                        .preference(
                            key: HelpTopicsKey.self,
                            value: [HelpTopic(title: .voiceToTheAgent, text: .voiceToTheAgentHelp)])
                }
                SettingsSection(title: .voiceStraightToPlonk, help: .voiceStraightToPlonkHelp) {
                    ToggleRow(
                        title: .voiceRunCommonHere,
                        detail: .voiceRunCommonHereHelp,
                        isOn: model.binding(\.voiceLocalCommands))
                }
            } trailing: {
                SettingsSection(title: .voicePlonkUnderstands) {
                    ForEach(
                        Array(LocalizedStringResource.voiceExamples.enumerated()), id: \.offset
                    ) { _, example in
                        Text(example)
                            .font(.system(size: 13))
                            .foregroundStyle(Ink.secondary)
                            .frame(minHeight: 38)
                    }
                }
            }
        }
    }
}
