import Foundation
import Testing

@testable import plonk

struct WorkspacePlanTests {

    private func item(
        _ app: String, bundleID: String? = nil,
        urls: [String]? = nil, args: [String]? = nil
    ) -> WorkspaceItem {
        WorkspaceItem(app: app, bundleID: bundleID, x: 0, y: 0, w: 0.5, h: 1, urls: urls, args: args)
    }

    @Test func windowsOfOneAppLaunchTogether() {
        let workspace = Workspace(items: [
            item("Safari", bundleID: "com.apple.Safari"),
            item("Terminal", bundleID: "com.apple.Terminal"),
            item("Safari", bundleID: "com.apple.Safari"),
        ])
        let groups = WorkspacePlan.groups(for: workspace)
        #expect(groups.count == 2)
        #expect(groups[0].itemIndices == [0, 2])
        #expect(groups[1].itemIndices == [1])
    }

    @Test func groupsFollowTheOrderTheyWereSavedIn() {
        let workspace = Workspace(items: [item("Terminal"), item("Safari")])
        #expect(WorkspacePlan.groups(for: workspace).map(\.app) == ["Terminal", "Safari"])
    }

    @Test func itemsWithoutABundleIDGroupByName() {
        let workspace = Workspace(items: [item("Safari"), item("safari")])
        #expect(WorkspacePlan.groups(for: workspace).count == 1)
    }

    @Test func whatAnAppOpensIsMergedAcrossItsWindows() {
        let workspace = Workspace(items: [
            item("Code", bundleID: "com.microsoft.VSCode", urls: ["~/a"], args: ["--new-window"]),
            item("Code", bundleID: "com.microsoft.VSCode", urls: ["~/b"]),
        ])
        let group = WorkspacePlan.groups(for: workspace)[0]
        #expect(group.urls == ["~/a", "~/b"])
        #expect(group.args == ["--new-window"])
    }

    @Test func appsListsEachAppOnce() {
        let workspace = Workspace(items: [
            item("Safari", bundleID: "com.apple.Safari"),
            item("Safari", bundleID: "com.apple.Safari"),
            item("Mail", bundleID: "com.apple.mail"),
        ])
        #expect(workspace.apps == ["Safari", "Mail"])
    }

    @Test func bareAndTildePathsBecomeFileURLs() throws {
        let home = try #require(WorkspaceLauncher.fileOrWebURL("~/Projects"))
        #expect(home.isFileURL)
        #expect(!home.path.hasPrefix("~"))
        #expect(WorkspaceLauncher.fileOrWebURL("/tmp")?.isFileURL == true)
        #expect(WorkspaceLauncher.fileOrWebURL("https://example.com")?.scheme == "https")
        #expect(WorkspaceLauncher.fileOrWebURL("  ") == nil)
        // Without a scheme there is nothing sensible to open.
        #expect(WorkspaceLauncher.fileOrWebURL("example.com") == nil)
    }
}
