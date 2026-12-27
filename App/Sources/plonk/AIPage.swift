import AppKit
import SwiftUI

// Agents and MCP: who is connected, how to connect one, and what to say to it.

struct AIPage: View {
    @ObservedObject var model: AppModel
    @State private var copied: String?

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
        PageShell(title: .pageAI, help: .aiAgentsHelp) {
            // With nothing connected there is no picker worth showing, and the
            // useful card is the command that connects something — so that goes
            // first until it has been run.
            if agentChoices.isEmpty {
                connect
                agents
            } else {
                agents
                connect
            }
            examples
        }
    }

    @ViewBuilder
    private var agents: some View {
        SettingsSection(title: .aiAgents) {
            if agentChoices.isEmpty {
                SettingBlock {
                    Text(.aiNoAgents)
                        .font(.system(size: 12))
                        .foregroundStyle(Ink.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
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

    private var connect: some View {
        SettingsSection(title: .aiConnect, help: .aiConnectHelp) {
            SettingRow(title: .aiLocalApi) {
                Text(verbatim: "127.0.0.1:\(ControlServer.port)")
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(Ink.secondary)
            }
            command("Claude Code", "claude mcp add plonk -- npx -y plonk-mcp")
            command("Codex CLI", "codex mcp add plonk -- npx -y plonk-mcp")
            command(
                String(localized: .aiAnyMcpClient),
                "command: npx, args: [\"-y\", \"plonk-mcp\"]")
        }
    }

    private func command(_ client: String, _ line: String) -> some View {
        SettingBlock {
            VStack(alignment: .leading, spacing: 4) {
                Text(client).font(.system(size: 12.5))
                Text(line)
                    .font(.system(size: 11.5, design: .monospaced))
                    .textSelection(.enabled)
                    .foregroundStyle(Ink.secondary)
            }
        }
    }

    private var examples: some View {
        SettingsSection(
            title: .aiTrySaying,
            help: .aiClickToCopy,
            notice: copied == nil ? nil : .info(.aiCopied)
        ) {
            ForEach(Array(LocalizedStringResource.aiExamples.enumerated()), id: \.offset) { _, example in
                SettingBlock {
                    Button {
                        let sentence = String(localized: example)
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(sentence, forType: .string)
                        copied = sentence
                    } label: {
                        HStack(spacing: 9) {
                            Image(systemName: "quote.bubble")
                                .font(.system(size: 12))
                                .foregroundStyle(Color.accentColor)
                            Text(example).font(.system(size: 12.5))
                            Spacer(minLength: 8)
                            Image(systemName: "doc.on.doc")
                                .font(.system(size: 11))
                                .muted()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
