import SwiftUI
import Testing

@testable import plonk

/// The states of Home and Workspaces a default config never shows, drawn the
/// way `PageSnapshotTests` draws a page. `PLONK_STATE` is a comma-separated
/// list, one picture each:
///
///     PLONK_STATE=guide,attention,busy,expanded,empty,rules,launch PLONK_SNAPSHOT=/tmp/home.png \
///         ./scripts/test.sh --filter HomeSnapshotTests
@MainActor
struct HomeSnapshotTests {
    nonisolated private static let environment = ProcessInfo.processInfo.environment

    @Test(.enabled(if: environment["PLONK_SNAPSHOT"] != nil && environment["PLONK_STATE"] != nil))
    func draw() async throws {
        let environment = Self.environment
        let url = URL(fileURLWithPath: try #require(environment["PLONK_SNAPSHOT"]))
        let size = (environment["PLONK_SIZE"] ?? "1040x720").split(separator: "x").compactMap { Double($0) }
        try #require(size.count == 2)
        let window = CGSize(width: size[0], height: size[1])
        let dark = environment["PLONK_THEME"] != "light"
        for state in (environment["PLONK_STATE"] ?? "").split(separator: ",").map(String.init) {
            let model = PageSnapshotTests.model(environment)
            model.config.workspaces["Work"] = Self.desk
            let png: Data
            switch state {
            case "launch":
                model.launchStatuses = Self.statuses
                let panel = WorkspaceLaunchPanel(model: model, onCancel: {}, onClose: {}).padding(20)
                png = try await PageSnapshotTests.png(
                    of: panel, size: CGSize(width: 380, height: 380), dark: dark)
            case "expanded":
                // Without the sidebar: what is open is the page's own state.
                let rail = window.width < MainWindowView.railBelow
                let page = WorkspacesPage(model: model, expanded: ["Work"])
                    .environment(\.narrowWindow, rail)
                    .foregroundStyle(Ink.text)
                    .background(Ink.page)
                    .glass(from: model)
                let width = window.width - (rail ? MainWindowView.rail : MainWindowView.wide) - Ink.inset
                png = try await PageSnapshotTests.png(
                    of: page, size: CGSize(width: width, height: window.height), dark: dark)
            default:
                apply(state, to: model)
                png = try await PageSnapshotTests.png(
                    of: MainWindowView(model: model), size: window, dark: dark, titled: true)
            }
            let name = "\(url.deletingPathExtension().lastPathComponent)-\(state).png"
            try png.write(to: url.deletingLastPathComponent().appendingPathComponent(name))
        }
    }

    private func apply(_ state: String, to model: AppModel) {
        model.selectedPage = "home"
        switch state {
        case "guide":
            model.config.gettingStartedHidden = false
            model.config.sawFirstSnap = false
            model.config.sawFirstAgent = false
            model.accessibilityGranted = false
            model.connectedAgents = []
            model.rectangleFound = true
        case "attention":
            model.accessibilityGranted = false
            model.screenRecordingGranted = false
            model.apiWarning = String(localized: .warningApiDidNotStart)
            model.configWarning = "config.json could not be read. A copy was kept beside it."
        case "busy":
            model.unavailableHotkeys = ["captureRegion", "showZones", "unsnap"]
            model.awakeHeld = true
            model.config.agentExclusive = true
            model.config.selectedAgent = "Cursor"
        case "rules":
            model.selectedPage = "zones"
            model.config.appRules = [
                AppRule(app: "com.apple.Safari", zone: 2), AppRule(app: "code", zone: 1, screenUUID: "away"),
            ]
        case "empty":
            model.selectedPage = "workspaces"
            model.config.workspaces = [:]
            model.accessibilityGranted = false
        default: break
        }
    }

    /// Five windows of four apps on two displays, one of them in no zone.
    private static let desk = Workspace(items: [
        WorkspaceItem(
            app: "Safari", bundlePath: "/Applications/Safari.app", screen: 0, x: 0, y: 0, w: 0.6, h: 1,
            urls: ["https://example.com"]),
        WorkspaceItem(
            app: "Notes", bundlePath: "/System/Applications/Notes.app", screen: 0, x: 0.6, y: 0, w: 0.4, h: 0.5),
        WorkspaceItem(
            app: "Terminal", bundlePath: "/System/Applications/Utilities/Terminal.app", screen: 0,
            x: 0.6, y: 0.5, w: 0.4, h: 0.5),
        WorkspaceItem(
            app: "Safari", bundlePath: "/Applications/Safari.app", windowIndex: 1, screen: 1, x: 0, y: 0, w: 0.5, h: 1),
        WorkspaceItem(app: "An app that is no longer here", screen: 1, x: 0.62, y: 0.2, w: 0.3, h: 0.5),
    ])

    private static let statuses = [
        LaunchStatus(id: 0, app: "Safari", bundlePath: "/Applications/Safari.app", state: .placed),
        LaunchStatus(
            id: 1, app: "Notes", bundlePath: "/System/Applications/Notes.app",
            state: .skipped(LaunchReason.alreadyOpen)),
        LaunchStatus(id: 2, app: "Terminal", bundlePath: nil, state: .waiting),
        LaunchStatus(id: 3, app: "Figma", bundlePath: nil, state: .failed(LaunchReason.notInstalled("Figma"))),
    ]
}
