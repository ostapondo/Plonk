import SwiftUI

// Settings, General: one switch per module, the login item, and what macOS has
// granted. The switches read and write Config.disabledFeatures, which is what
// the sidebar, the menu, the shortcuts and the API ask.

struct FeaturesPage: View {
    @ObservedObject var model: AppModel

    var body: some View {
        PageShell(title: .pageFeatures) {
            Columns {
                SettingsSection(title: .featuresSwitches, help: .featuresHelp) {
                    ForEach(Feature.allCases) { feature in
                        ToggleRow(
                            title: feature.title, detail: feature.detail, icon: feature.icon,
                            isOn: model.binding(feature))
                    }
                }
            } trailing: {
                SettingsSection(title: .featuresStartup) {
                    ToggleRow(
                        title: .homeLaunchAtLogin,
                        isOn: model.binding(
                            \.loginItemRegistered,
                            set: { $0.update(\.launchAtLogin, to: $1) }))
                }
                SettingsSection(title: .featuresPermissions) {
                    permission(
                        .appAccessibility, detail: .featuresAccessibilityDetail,
                        granted: model.accessibilityGranted, grant: PrivacySettings.openAccessibility)
                    permission(
                        .appScreenRecording, detail: .featuresScreenRecordingDetail,
                        granted: model.screenRecordingGranted, grant: PrivacySettings.openScreenRecording)
                }
            }
        }
    }

    private func permission(
        _ title: LocalizedStringResource, detail: LocalizedStringResource, granted: Bool,
        grant: @escaping () -> Void
    ) -> some View {
        SettingRow(title: title, detail: detail, notice: granted ? nil : .warning(.featuresNotGranted)) {
            if granted {
                Text(.featuresGranted).font(.system(size: 13)).foregroundStyle(Ink.secondary)
            } else {
                Button(String(localized: .appGrant), action: grant)
                    .buttonStyle(.chip)
                    .accessibilityLabel(Text(.appGrantNamed(String(localized: title))))
            }
        }
    }
}
