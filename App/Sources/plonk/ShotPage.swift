import AppKit
import SwiftUI

// Screenshots: take one, mark it up, and lift the words out of anything that is
// only pixels.

struct ShotPage: View {
    @ObservedObject var model: AppModel
    @State private var folderDraft = ""

    var body: some View {
        PageShell(title: .pageShot, subtitle: .shotCaptureHelp) {
            SettingsCard(title: .shotCapture) {
                SettingBlock {
                    HStack(spacing: 8) {
                        // Chips, not system buttons: bordered draws its label in
                        // the accent on a barely-there fill, so next to one
                        // prominent button the other two read as a segmented
                        // control with Region selected, not as three actions.
                        Button(String(localized: .shotCaptureRegion)) { model.actions?.capture(.region) }
                            .buttonStyle(.chipProminent)
                        Button(String(localized: .shotCaptureWindow)) { model.actions?.capture(.window) }
                            .buttonStyle(.chip)
                        Button(String(localized: .shotCaptureScreen)) { model.actions?.capture(.screen) }
                            .buttonStyle(.chip)
                    }
                }
                SettingRow(title: .shotAfterCapture) {
                    Picker("", selection: model.binding(\.shotAfterCapture)) {
                        Text(.shotAfterQuickActions).tag(ShotAfterCapture.quickActions)
                        Text(.shotAfterEditor).tag(ShotAfterCapture.editor)
                    }
                    .labelsHidden()
                    .fixedSize()
                }
                SettingRow(title: .shotPinMode) {
                    Picker("", selection: model.binding(\.shotPinMode)) {
                        ForEach(ShotPinMode.allCases, id: \.self) { mode in Text(mode.title).tag(mode) }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
                SettingRow(title: .shotScrollTitle) {
                    Picker("", selection: model.binding(\.shotScrollMode)) {
                        ForEach(ShotScrollMode.allCases, id: \.self) { mode in Text(mode.title).tag(mode) }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
            }
            SettingsCard(title: .annotationDefaultStyles) {
                ForEach(Annotation.Kind.styleOrder) { kind in
                    if let path = kind.stylePath {
                        let style = model.binding(path)
                        AnnotationStyleSettingRow(kind: kind, width: style.width, color: style.color)
                    }
                }
                let textStyle = model.binding(\.shotAnnotationStyles.text)
                AnnotationStyleSettingRow(kind: .text, width: textStyle.width, color: textStyle.color)
                let stepStyle = model.binding(\.shotAnnotationStyles.stepNumber)
                AnnotationStyleSettingRow(kind: .stepNumber, width: stepStyle.width, color: stepStyle.color)
                AnnotationStyleSettingRow(kind: .mosaic, width: model.binding(\.shotAnnotationStyles.mosaicBlockSize))
            }
            SettingsCard(title: .commonShortcuts) {
                SettingBlock {
                    ShortcutRows(model: model, actions: HotkeyAction.owned(by: "shot"))
                }
            }
            SettingsCard(title: .shotText, note: .shotTextHelp) {
                SettingRow(title: .shotLanguage) {
                    Picker("", selection: language) {
                        Text(.shotLanguageAutomatic).tag("")
                        Divider()
                        ForEach(model.supportedTextLanguages, id: \.self) { Text($0).tag($0) }
                    }
                    .labelsHidden()
                    .fixedSize()
                    .disabled(model.supportedTextLanguages.isEmpty)
                }
            }
            SettingsCard(title: .shotOutput) {
                ToggleRow(
                    title: .shotCopyOnSave,
                    isOn: model.binding(\.shotCopyToClipboard))
                SettingRow(title: .shotSaveFolder) {
                    HStack(spacing: 7) {
                        // Committed on Return or when focus leaves, so typing a
                        // path does not rewrite the config on every keystroke.
                        TextField(text: $folderDraft) { Text(.shotSaveFolder) }
                            .textFieldStyle(.roundedBorder)
                            .labelsHidden()
                            // Flexible: with a rigid 190 the row keeps its width
                            // when the card runs out, and it is the button that
                            // gets crushed to a sliver. The field gives instead.
                            .frame(minWidth: 120, maxWidth: 190)
                            .onSubmit(commitFolder)
                        Button(String(localized: .commonChoose), action: chooseFolder)
                            .buttonStyle(.chip)
                            .fixedSize()
                    }
                    .controlSize(.small)
                }
                if !model.shotStatus.isEmpty {
                    SettingBlock {
                        Text(model.shotStatus).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .onAppear { folderDraft = model.config.shotFolder }
        .onChange(of: model.config.shotFolder) { folderDraft = $0 }
        .onDisappear(perform: commitFolder)
    }

    /// One language at a time here; the API takes the full list for callers
    /// that know they are looking at two.
    private var language: Binding<String> {
        Binding(
            get: { model.config.textLanguages.first ?? "" },
            set: { model.actions?.update(\.textLanguages, to: $0.isEmpty ? [] : [$0]) }
        )
    }

    private func commitFolder() {
        let folder = folderDraft.trimmingCharacters(in: .whitespaces)
        guard !folder.isEmpty, folder != model.config.shotFolder else { return }
        model.actions?.update(\.shotFolder, to: folder)
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        if panel.runModal() == .OK, let url = panel.url {
            folderDraft = url.path
            model.actions?.update(\.shotFolder, to: url.path)
        }
    }
}
