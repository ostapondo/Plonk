import AppKit
import SwiftUI

// Agents and MCP: who is connected, how to connect one, and what to say to it.

struct AIPage: View {
    @ObservedObject var model: AppModel
    /// What was last copied, for as long as its button says so.
    @State private var copied: String?
    @State private var showsEveryExample = false

    /// Everything the picker can offer: whoever is online, plus the current
    /// pick even when its session is gone, so it can still be cleared.
    private var agentChoices: [String] {
        var names = model.connectedAgents
        if let selected = model.config.selectedAgent, !names.contains(selected) { names.append(selected) }
        return names
    }

    private var selectedAgent: Binding<String> {
        Binding(
            get: { model.config.selectedAgent ?? "" },
            set: { model.actions?.update(\.selectedAgent, to: $0.isEmpty ? nil : $0) }
        )
    }

    var body: some View {
        PageShell(title: .pageAI) {
            // Two only where a command fits on its line.
            Columns(breakpoint: 720) {
                // With nothing connected there is no picker worth showing, and
                // the useful section is the one that connects something, so
                // that goes first until it has been run.
                if agentChoices.isEmpty {
                    connect
                    agents
                } else {
                    agents
                    connect
                }
            } trailing: {
                examples
            }
        }
        .task(id: copied) {
            guard copied != nil, (try? await Task.sleep(for: .seconds(2))) != nil else { return }
            copied = nil
        }
    }

    private var agents: some View {
        SettingsSection(
            title: .aiAgents, help: .aiAgentsHelp, notice: agentChoices.isEmpty ? .info(.aiNoAgents) : nil
        ) {
            if !agentChoices.isEmpty {
                SettingRow(title: .aiActiveAgent) {
                    SelectMenu(
                        title: .aiActiveAgent, selection: selectedAgent,
                        sections: [
                            [SelectOption(.aiAnyAgent, "")],
                            agentChoices.map { name in
                                SelectOption(
                                    verbatim: model.connectedAgents.contains(name)
                                        ? name : String(localized: .aiAgentOffline(name)), name)
                            },
                        ])
                }
                ToggleRow(
                    title: .aiExclusive,
                    detail: .aiExclusiveHelp,
                    isOn: model.binding(\.agentExclusive)
                )
                .disabled(model.config.selectedAgent == nil)
            }
        }
    }

    // MARK: - Connecting

    private var connect: some View {
        SettingsSection(
            title: .aiConnect, help: .aiConnectHelp,
            notice: model.apiWarning.map { Notice(text: $0, tone: .warning) }
        ) {
            SettingRow(title: .aiLocalApi) {
                Text(verbatim: "127.0.0.1:\(ControlServer.port)")
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(Ink.secondary)
                    .textSelection(.enabled)
            }
            command("Claude Code", "claude mcp add plonk -- npx -y plonk-mcp")
            command("Codex CLI", "codex mcp add plonk -- npx -y plonk-mcp")
            command(.aiAnyMcpClient, "command: npx, args: [\"-y\", \"plonk-mcp\"]")
        }
    }

    /// What Copy copies is under the name, because it goes into a terminal or
    /// a config next. Where it is cut, the whole of it is on hover and in the
    /// "?".
    private func command(_ client: LocalizedStringResource, _ line: String) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(client).fixedSize(horizontal: false, vertical: true)
                Text(verbatim: line)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Ink.secondary)
                    .lineLimit(1)
                    .textSelection(.enabled)
                    .help(line)
            }
            Spacer(minLength: 0)
            Button(String(localized: copied == line ? .aiCopied : .aiCopy)) { copy(line) }
                .buttonStyle(.chip)
                .fixedSize()
                .accessibilityLabel(Text(.aiCopyFor(String(localized: client))))
        }
        .font(.system(size: 13))
        .padding(.vertical, 8)
        .preference(
            key: HelpTopicsKey.self,
            value: [HelpTopic(title: client, text: LocalizedStringResource(stringLiteral: line))])
    }

    private func copy(_ text: String) {
        NSPasteboard.general.replaceContents(with: text)
        copied = text
        AccessibilityNotification.Announcement(String(localized: .aiCopied)).post()
    }

    // MARK: - Examples

    private static let firstExamples = 4

    @ViewBuilder private var examples: some View {
        let all = LocalizedStringResource.aiExamples
        VStack(alignment: .leading, spacing: 8) {
            SettingsSection(title: .aiTrySaying, help: .aiClickToCopy) {
                ForEach(
                    Array(all.prefix(showsEveryExample ? all.count : Self.firstExamples).enumerated()), id: \.offset
                ) { _, example in
                    let sentence = String(localized: example)
                    ExampleRow(sentence: sentence, copied: copied == sentence) { copy(sentence) }
                }
            }
            if !showsEveryExample {
                Button(String(localized: .aiShowMore(all.count - Self.firstExamples))) { showsEveryExample = true }
                    .buttonStyle(.chip)
            }
        }
    }
}

/// A sentence to say to an agent. The whole row copies it.
private struct ExampleRow: View {
    let sentence: String
    let copied: Bool
    let copy: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: copy) {
            HStack(spacing: 8) {
                Text(sentence)
                    .font(.system(size: 13))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                ZStack(alignment: .trailing) {
                    Text(.aiCopied).font(.system(size: 12)).opacity(copied ? 1 : 0)
                    Image(systemName: "doc.on.doc").font(.system(size: 11)).opacity(hovered && !copied ? 1 : 0)
                }
                .muted()
                .accessibilityHidden(true)
            }
            .padding(.vertical, 8)
            .frame(minHeight: 40)
            .contentShape([.interaction, .focusEffect], Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .accessibilityHint(Text(.aiClickToCopy))
    }
}
