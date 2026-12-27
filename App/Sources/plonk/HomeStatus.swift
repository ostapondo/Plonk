import AppKit
import SwiftUI

// The two things that answer "can an agent actually reach this?" — who is
// connected, and where the API is.

struct HomeStatus: View {
    @ObservedObject var model: AppModel

    var body: some View {
        agents
        api
    }

    // MARK: - Agents

    private var agents: some View {
        SettingsSection(title: .homeConnectedAgents) {
            if model.connectedAgents.isEmpty {
                line {
                    Text(.homeNoAgentYet)
                        .foregroundStyle(Ink.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Button(String(localized: .homeSetOneUp)) { model.selectedPage = "ai" }.buttonStyle(.textLink)
                }
            }
            ForEach(model.connectedAgents, id: \.self) { name in
                let driving = driving(name)
                line {
                    Circle()
                        .fill(driving ? Ink.accent : Ink.switchOff)
                        .frame(width: 6, height: 6)
                        .accessibilityHidden(true)
                    Text(name).lineLimit(1)
                    Spacer(minLength: 0)
                    fact(driving ? .homeDriving : .homeIdle)
                }
                .accessibilityElement(children: .combine)
            }
            ToggleRow(title: .aiExclusive, isOn: model.binding(\.agentExclusive))
                .disabled(model.config.selectedAgent == nil)
        }
    }

    /// With no agent selected every agent may drive, so every one of them is
    /// driving; that is what an empty selection means, not "none of them".
    private func driving(_ name: String) -> Bool {
        guard model.config.agentExclusive, let selected = model.config.selectedAgent else { return true }
        return selected == name
    }

    // MARK: - Local API

    private var api: some View {
        SettingsSection(
            title: .aiLocalApi, help: .homeLoopbackOnly,
            notice: model.apiWarning.map { Notice(text: $0, tone: .warning) }
        ) {
            SettingBlock {
                HStack(spacing: 10) {
                    Text(verbatim: "127.0.0.1:\(ControlServer.port)")
                        .font(.system(size: 12, design: .monospaced))
                        .textSelection(.enabled)
                    Spacer(minLength: 0)
                    if model.apiWarning == nil { fact(.homeListening) }
                }
                NoticeText(.info(.homeLoopbackShort))
            }
            // Shown, never copied: a token on the pasteboard is a token every
            // other app on the Mac can read, and the MCP server reads the file
            // for itself.
            SettingRow(title: .homeToken, detail: .homeTokenStored) {
                Button(String(localized: .homeReveal)) {
                    NSWorkspace.shared.activateFileViewerSelecting([APIToken.url()])
                }
                .buttonStyle(.textLink)
            }
        }
    }

    private func fact(_ text: LocalizedStringResource) -> some View {
        Text(text).font(.system(size: 12)).muted()
    }

    private func line<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        SettingBlock { HStack(spacing: 10) { content() } }
    }
}
