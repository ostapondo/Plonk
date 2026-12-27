import SwiftUI

// Voice: hold a key, say where the window goes. Recognition runs on this Mac.

struct VoicePage: View {
    @ObservedObject var model: AppModel

    var body: some View {
        PageShell(title: .pageVoice, help: .voicePushToTalkHelp) {
            SettingsSection(title: .voicePushToTalk) {
                ShortcutRows(model: model, actions: HotkeyAction.owned(by: "voice"))
            }
            SettingsSection(title: .voiceStraightToPlonk, help: .voiceStraightToPlonkHelp) {
                ToggleRow(
                    title: .voiceRunCommonHere,
                    detail: .voiceRunCommonHereHelp,
                    isOn: model.binding(\.voiceLocalCommands))
                SettingBlock {
                    ForEach(
                        Array(LocalizedStringResource.voiceExamples.enumerated()),
                        id: \.offset
                    ) { _, example in
                        Text(example)
                            .font(.system(size: 12))
                            .foregroundStyle(Ink.secondary)
                    }
                }
            }
            SettingsSection(title: .voiceToTheAgent) {
                SettingBlock {
                    Text(.voiceToTheAgentHelp)
                        .font(.system(size: 12))
                        .foregroundStyle(Ink.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
