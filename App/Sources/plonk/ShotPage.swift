import AppKit
import SwiftUI

// Screenshots: take one, mark it up, and lift the words out of anything that is
// only pixels.

struct ShotPage: View {
    @ObservedObject var model: AppModel
    @State private var folderDraft = ""
    @FocusState private var editingFolder: Bool
    @Environment(\.narrowWindow) private var narrow

    var body: some View {
        PageShell(title: .pageShot, help: .shotCaptureHelp) {
            if narrow {
                MoreMenu { others }
            } else {
                others.buttonStyle(.chip)
            }
            button(.shotCaptureRegion, .region).buttonStyle(.chipProminent)
        } content: {
            Columns {
                capture
                text
            } trailing: {
                output
                SettingsSection(title: .commonShortcuts) {
                    ShortcutRows(model: model, actions: HotkeyAction.owned(by: "shot"))
                }
            }
            styles
        }
        .onAppear { folderDraft = model.config.shotFolder }
        .onChange(of: model.config.shotFolder) { folderDraft = $0 }
        .onChange(of: editingFolder) { if !$0 { commitFolder() } }
        .onDisappear(perform: commitFolder)
    }

    // MARK: - Actions

    @ViewBuilder private var others: some View {
        button(.shotCaptureScreen, .screen)
        button(.shotCaptureWindow, .window)
    }

    private func button(_ title: LocalizedStringResource, _ mode: CaptureMode) -> some View {
        Button(String(localized: title)) { model.actions?.capture(mode) }
    }

    // MARK: - Sections

    private var capture: some View {
        SettingsSection(title: .shotCapture) {
            SelectRow(
                title: .shotAfterCapture, selection: model.binding(\.shotAfterCapture),
                options: [
                    SelectOption(.shotAfterQuickActions, .quickActions), SelectOption(.shotAfterOpenEditor, .editor),
                ])
            SelectRow(
                title: .shotPinMode, selection: model.binding(\.shotPinMode),
                options: ShotPinMode.allCases.map { SelectOption($0.title, $0) })
            SelectRow(
                title: .shotScrollMode, selection: model.binding(\.shotScrollMode),
                options: ShotScrollMode.allCases.map { SelectOption($0.title, $0) })
        }
    }

    private var text: some View {
        SettingsSection(title: .shotText, help: .shotTextHelp) {
            SettingRow(title: .shotLanguage) {
                SelectMenu(
                    title: .shotLanguage, selection: language,
                    sections: [
                        [SelectOption(.shotLanguageAutomatic, "")],
                        model.supportedTextLanguages.map { SelectOption(verbatim: $0, $0) },
                    ]
                )
                .disabled(model.supportedTextLanguages.isEmpty)
            }
        }
    }

    private var output: some View {
        SettingsSection(title: .shotOutput) {
            ToggleRow(title: .shotCopyOnSave, isOn: model.binding(\.shotCopyToClipboard))
            SettingRow(title: .shotSaveFolder) {
                HStack(spacing: 12) {
                    // Committed on Return or when focus leaves, so typing a
                    // path does not rewrite the config on every keystroke.
                    TextField(text: $folderDraft) { Text(.shotSaveFolder) }
                        .textFieldStyle(.plain)
                        .labelsHidden()
                        .focused($editingFolder)
                        .padding(.horizontal, 12)
                        .frame(height: 32)
                        .well()
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(editingFolder ? Ink.accent : .clear).allowsHitTesting(false)
                        )
                        // The field gives when the row runs out, not the button.
                        .frame(minWidth: 80, idealWidth: 140, maxWidth: 140)
                        .help(model.config.shotFolder)
                        .onSubmit(commitFolder)
                    Button(String(localized: .commonChoose), action: chooseFolder)
                        .buttonStyle(.chip)
                }
            }
            if !model.shotStatus.isEmpty {
                SettingBlock {
                    Text(model.shotStatus).font(.system(size: 12)).foregroundStyle(Ink.secondary)
                }
            }
        }
    }

    private var styles: some View {
        SettingsSection(title: .annotationDefaultStyles) {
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
