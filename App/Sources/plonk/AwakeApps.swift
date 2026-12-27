import AppKit
import SwiftUI

// The apps that arm the session, as a list of apps rather than of strings.
//
// Unlike ExcludedApps these are matched exactly, not as patterns: the question
// is "is Teams running", which a bundle id answers and a substring only
// guesses at. So there is no free-text field here — an app that is not
// installed cannot be running, and nothing would be gained by naming it.

/// The rows of the section it is put in: one per app, then the one that adds.
struct AwakeApps: View {
    @ObservedObject var model: AppModel

    var body: some View {
        ForEach(model.config.awakeApps, id: \.self) { row(for: $0) }
        SettingBlock {
            // The buttons go under the name where they do not fit beside it.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    adding.fixedSize()
                    Spacer(minLength: 0)
                    buttons
                }
                VStack(alignment: .leading, spacing: 8) {
                    adding
                    buttons
                }
            }
        }
        .padding(.vertical, -2)
    }

    private var adding: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(.awakeAddApp)
            if model.config.awakeApps.isEmpty { NoticeText(.info(.awakeNoApps)) }
        }
    }

    private var buttons: some View {
        HStack(spacing: 8) {
            Menu(String(localized: .awakeAddRunning)) {
                ForEach(AppPicker.runningApps, id: \.bundleIdentifier) { app in
                    Button(app.localizedName ?? String(localized: .awakeUnnamed)) {
                        add(app.bundleIdentifier ?? "")
                    }
                }
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            Button(String(localized: .commonChoose), action: chooseApp)
                .accessibilityLabel(Text(.excludedChooseApp))
        }
        .buttonStyle(.chip)
        .fixedSize()
    }

    private func row(for id: String) -> some View {
        let known = AppPicker.installedApp(for: id)
        let name = known?.name ?? id
        return HStack(spacing: 10) {
            if let icon = known?.icon {
                Image(nsImage: icon).resizable().frame(width: 20, height: 20).accessibilityHidden(true)
            }
            Text(name).font(.system(size: 13)).lineLimit(1).truncationMode(.middle).help(id)
            Spacer(minLength: 8)
            Button(String(localized: .awakeRemove)) {
                model.actions?.update(\.awakeApps, to: model.config.awakeApps.filter { $0 != id })
            }
            .buttonStyle(.chip)
            .accessibilityLabel(Text(.awakeRemoveNamed(name)))
        }
        .frame(minHeight: 44)
    }

    private func chooseApp() {
        for url in AppPicker.chooseApps(prompt: .awakePrompt) {
            guard let id = Bundle(url: url)?.bundleIdentifier else { continue }
            add(id)
        }
    }

    private func add(_ id: String) {
        let trimmed = id.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, !model.config.awakeApps.contains(trimmed) else { return }
        model.actions?.update(\.awakeApps, to: model.config.awakeApps + [trimmed])
    }
}
