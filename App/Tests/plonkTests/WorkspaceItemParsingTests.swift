import Foundation
import Testing

@testable import plonk

struct WorkspaceItemParsingTests {

    @Test func parsesEverythingAnAgentCanSend() throws {
        let item = try #require(
            WorkspaceItem(dict: [
                "app": "Visual Studio Code",
                "bundle_id": "com.microsoft.VSCode",
                "window_index": 2,
                "screen": 1,
                "screen_uuid": "uuid-1",
                "frame": ["x": 0, "y": 0.5, "w": 0.5, "h": 0.5],
                "minimized": true,
                "urls": ["~/Projects", ""],
                "args": ["--new-window"],
            ]))
        #expect(item.bundleID == "com.microsoft.VSCode")
        #expect(item.windowIndex == 2)
        #expect(item.screenUUID == "uuid-1")
        #expect(item.minimized == true)
        #expect(item.urls == ["~/Projects"])
        #expect(item.launchKey == "com.microsoft.VSCode")
    }

    @Test func rejectsMissingApp() {
        #expect(WorkspaceItem(dict: ["frame": ["x": 0, "y": 0, "w": 1, "h": 1]]) == nil)
    }

    /// The frames WindowManager reports are built from CGFloats, which is its
    /// own struct: a [String: CGFloat] does not cast to [String: Double], and a
    /// snapshot that trips over that silently saves nothing.
    @Test func parsesAWindowListedWithCoreGraphicsNumbers() throws {
        var entry: [String: Any] = [
            "app": "Google Chrome",
            "bundle_id": "com.google.Chrome",
            "bundle_path": "/Applications/Google Chrome.app",
            "minimized": false,
            "screen": 0,
            "window_index": 1,
        ]
        let width: CGFloat = 1728
        entry["fraction"] = [
            "x": Double(round(0 / width * 100) / 100),
            "y": 0.0,
            "w": Double(round(width / width * 100) / 100),
            "h": 1.0,
        ]
        let item = try #require(WorkspaceItem(window: entry, screenUUID: "uuid-1"))
        #expect(item.app == "Google Chrome")
        #expect(item.bundleID == "com.google.Chrome")
        #expect(item.windowIndex == 1)
        #expect(item.screenUUID == "uuid-1")
        #expect(item.w == 1)
    }

    @Test func minimizedWindowsAreNotWorthSnapshotting() {
        let entry: [String: Any] = [
            "app": "Claude", "minimized": true, "screen": 0,
            "fraction": ["x": 0.0, "y": 0.0, "w": 1.0, "h": 1.0],
        ]
        #expect(WorkspaceItem(window: entry) == nil)
    }

    @Test func aWindowWithNoFractionIsSkipped() {
        #expect(WorkspaceItem(window: ["app": "Claude", "minimized": false, "screen": 0]) == nil)
    }

    @Test func roundTripsThroughItsDictionary() throws {
        let original = WorkspaceItem(
            app: "Safari", bundleID: "com.apple.Safari",
            screen: 1, x: 0.5, y: 0, w: 0.5, h: 1)
        let copy = try #require(WorkspaceItem(dict: original.asDict))
        #expect(copy.app == original.app)
        #expect(copy.bundleID == original.bundleID)
        #expect(copy.screen == 1)
        #expect(abs(copy.x - 0.5) < 0.001)
    }
}
