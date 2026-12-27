import SwiftUI

// What is installed, what is on offer, and the one outbound connection the app
// is allowed to make.

struct UpdatePage: View {
    @ObservedObject var model: AppModel

    private var isBusy: Bool {
        ["checking", "downloading", "verifying", "installing"].contains(model.updatePhase)
    }

    private var hasUpdate: Bool { !model.updateAvailableVersion.isEmpty }

    /// Where the check or the install has got to. An update on offer needs no
    /// line of its own: the version beside "Available" is that.
    static func notice(phase: String, status: String) -> Notice? {
        guard !status.isEmpty, phase != "available" else { return nil }
        return Notice(text: status, tone: phase == "failed" ? .error : .plain)
    }

    var body: some View {
        PageShell(title: .pageUpdate) {
            Button(String(localized: .updateCheckNow)) { model.actions?.checkForUpdates() }
                .buttonStyle(.chip)
                .disabled(isBusy)
            Button(String(localized: .updateReleaseNotes)) { model.actions?.openReleasePage() }
                .buttonStyle(.chip)
            if hasUpdate {
                Button(String(localized: .updateInstallAndRelaunch)) { model.actions?.installUpdate() }
                    .buttonStyle(.chipProminent)
                    .disabled(isBusy)
            }
        } content: {
            SettingsSection(
                title: .updateVersion, help: .updateInstallHelp,
                notice: Self.notice(phase: model.updatePhase, status: model.updateStatus)
            ) {
                if model.updatePhase == "downloading" {
                    SettingBlock { ProgressView(value: model.updateProgress).tint(Ink.accent) }
                }
                SettingRow(title: .updateInstalled) {
                    Text(
                        model.appVersion.isEmpty
                            ? String(localized: .updateUnbundled) : model.appVersion
                    )
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(Ink.secondary)
                }
                if hasUpdate {
                    SettingRow(title: .updateAvailable) {
                        Text(model.updateAvailableVersion)
                            .font(.system(size: 13, weight: .medium, design: .monospaced))
                    }
                }
            }
            if hasUpdate && !model.updateNotes.isEmpty { notes }
            SettingsSection(title: .updateChecks, help: .updatePrivacy, notice: .info(.updatePrivacyShort)) {
                ToggleRow(
                    title: .updateAutomatically,
                    detail: .updateAutomaticallyDetail,
                    isOn: model.binding(\.updateCheckAutomatically)
                )
                .transformPreference(HelpTopicsKey.self) { $0.append(HelpTopic(text: .updateOff)) }
            }
        }
    }

    private var notes: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHead(title: .updateWhatsNew(model.updateAvailableVersion))
            ScrollView {
                Text(model.updateNotes)
                    .font(.system(size: 13))
                    .foregroundStyle(Ink.secondary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
            }
            .frame(height: 180)
            .well(radius: Ink.radius)
        }
    }
}
