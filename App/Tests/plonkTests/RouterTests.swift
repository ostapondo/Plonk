import Foundation
import Testing

@testable import plonk

// Routes that do not touch Accessibility or the screen. Window placement and
// /state need a real desktop session, so they stay out of the suite.
struct RouterTests {

    private let sampleItem: [String: Any] = [
        "app": "Safari",
        "frame": ["x": 0, "y": 0, "w": 0.5, "h": 1],
    ]

    /// The MCP server's liveness check, so it must not depend on Accessibility.
    @Test func pingAnswersWithoutPermissions() {
        let h = RouterHarness()
        let response = h.get("/ping")
        #expect(response.status == 200)
        #expect(response.json["ok"] as? Bool == true)
    }

    @Test func unknownRouteIsNotFound() {
        let h = RouterHarness()
        #expect(h.get("/nope").status == 404)
    }

    @Test func layoutWithoutItemsIsRejected() {
        let h = RouterHarness()
        #expect(h.post("/layout", [:]).status == 400)
        #expect(h.post("/layout", ["items": []]).status == 400)
    }

    @Test func savingAWorkspaceStoresIt() {
        let h = RouterHarness()
        let response = h.post("/workspaces/save", ["name": " work ", "items": [sampleItem]])
        #expect(response.status == 200)
        #expect(response.json["saved"] as? String == "work")
        #expect(h.store.config.workspaces["work"]?.items.count == 1)
    }

    @Test func savingAWorkspaceKeepsWhatAnAppShouldOpen() throws {
        let h = RouterHarness()
        let item: [String: Any] = [
            "app": "Visual Studio Code",
            "bundle_id": "com.microsoft.VSCode",
            "frame": ["x": 0, "y": 0, "w": 0.5, "h": 1],
            "urls": ["~/Projects/plonk"],
        ]
        #expect(h.post("/workspaces/save", ["name": "work", "items": [item]]).status == 200)
        let saved = try #require(h.store.config.workspaces["work"]?.items.first)
        #expect(saved.bundleID == "com.microsoft.VSCode")
        #expect(saved.urls == ["~/Projects/plonk"])
    }

    @Test func savingAWorkspaceNeedsAName() {
        let h = RouterHarness()
        #expect(h.post("/workspaces/save", ["items": [sampleItem]]).status == 400)
        #expect(h.post("/workspaces/save", ["name": "   ", "items": [sampleItem]]).status == 400)
    }

    /// Editing the items of a workspace must not silently reset how it launches.
    @Test func resavingKeepsTheLaunchBehavior() {
        let h = RouterHarness()
        _ = h.post("/workspaces/save", ["name": "work", "items": [sampleItem], "move_existing": false])
        _ = h.post("/workspaces/save", ["name": "work", "items": [sampleItem]])
        #expect(h.store.config.workspaces["work"]?.moveExisting == false)
    }

    /// A frame outside the screen used to be saved and then placed the window
    /// where nobody could reach it.
    @Test func savingRejectsFramesOutsideTheScreen() {
        let h = RouterHarness()
        let outside: [String: Any] = ["app": "Safari", "frame": ["x": 0.6, "y": 0, "w": 0.5, "h": 1]]
        #expect(h.post("/workspaces/save", ["name": "work", "items": [outside]]).status == 400)
        #expect(h.store.config.workspaces["work"] == nil)
    }

    /// One bad item used to be dropped silently, saving a workspace short a window.
    @Test func savingRejectsTheWholeRequestWhenAnItemIsBad() {
        let h = RouterHarness()
        let bad: [String: Any] = ["frame": ["x": 0, "y": 0, "w": 1, "h": 1]]
        #expect(h.post("/workspaces/save", ["name": "work", "items": [sampleItem, bad]]).status == 400)
        #expect(h.store.config.workspaces["work"] == nil)
    }

    @Test func layoutReportsAnOutOfRangeFramePerItem() throws {
        let h = RouterHarness()
        let outside: [String: Any] = ["app": "Safari", "frame": ["x": 0, "y": 0, "w": 2, "h": 1]]
        let response = h.post("/layout", ["items": [outside]])
        #expect(response.status == 200)
        let results = try #require(response.json["results"] as? [[String: Any]])
        #expect(results.first?["ok"] as? Bool == false)
    }

    @Test func launchingAnUnknownWorkspaceIsNotFound() {
        let h = RouterHarness()
        #expect(h.post("/workspaces/launch", ["name": "nope"]).status == 404)
    }

    @Test func launchingPassesTheWorkspaceAndScreenOn() throws {
        let h = RouterHarness()
        _ = h.post("/workspaces/save", ["name": "work", "items": [sampleItem]])
        var launched: (name: String, apps: [String], screen: Int?)?
        h.router.launchWorkspace = { name, workspace, screen, done in
            launched = (name, workspace.apps, screen)
            done([["ok": true, "app": "Safari"]])
        }
        let response = h.post("/workspaces/launch", ["name": "work", "screen": 0])
        #expect(response.status == 200)
        #expect(response.json["ok"] as? Bool == true)
        #expect(launched?.name == "work")
        #expect(launched?.apps == ["Safari"])
        #expect(launched?.screen == 0)
    }

    @Test func deletingReportsWhetherItExisted() {
        let h = RouterHarness()
        _ = h.post("/workspaces/save", ["name": "work", "items": [sampleItem]])
        #expect(h.post("/workspaces/delete", ["name": "work"]).status == 200)
        #expect(h.post("/workspaces/delete", ["name": "work"]).status == 404)
    }

    /// Saved layouts became workspaces; the old paths still reach them.
    @Test func layoutRoutesAreAliasesOfTheWorkspaceRoutes() {
        let h = RouterHarness()
        #expect(h.post("/layouts/save", ["name": "work", "items": [sampleItem]]).status == 200)
        #expect(h.store.config.workspaces["work"]?.items.count == 1)

        var launchedName: String?
        h.router.launchWorkspace = { name, _, _, done in
            launchedName = name
            done([])
        }
        #expect(h.post("/layouts/apply", ["name": "work"]).status == 200)
        #expect(launchedName == "work")
        #expect(h.post("/layouts/delete", ["name": "work"]).status == 200)
    }

    @Test func workspaceChangesNotifyTheUI() {
        let h = RouterHarness()
        let before = h.router.changes.rev
        var events: [String] = []
        h.router.changes.onEvent = { _, what in events.append(what) }
        _ = h.post("/workspaces/save", ["name": "work", "items": [sampleItem]])
        _ = h.post("/workspaces/delete", ["name": "work"])
        #expect(events.filter { $0 == "config" }.count == 2)
        #expect(h.router.changes.rev > before)
    }

    @Test func zoneSetsAreValidatedAgainstScreenBounds() {
        let h = RouterHarness()
        let outside: [String: Any] = ["x": 0.6, "y": 0, "w": 0.5, "h": 1]
        #expect(h.post("/zones/save", ["name": "bad", "zones": [outside]]).status == 400)
        #expect(h.post("/zones/save", ["name": "bad", "zones": []]).status == 400)
        #expect(h.store.config.zoneSets["bad"] == nil)
    }

    @Test func savingAZoneSetStoresIt() {
        let h = RouterHarness()
        let zones: [[String: Any]] = [
            ["x": 0, "y": 0, "w": 0.5, "h": 1],
            ["x": 0.5, "y": 0, "w": 0.5, "h": 1],
        ]
        let response = h.post("/zones/save", ["name": "coding", "zones": zones])
        #expect(response.status == 200)
        #expect(h.store.config.zoneSets["coding"]?.count == 2)
    }

    @Test func assigningAnUnknownZoneSetIsNotFound() {
        let h = RouterHarness()
        #expect(h.post("/zones/assign", ["screen": 0, "name": "nope"]).status == 404)
    }

    @Test func assigningNeedsAScreen() {
        let h = RouterHarness()
        #expect(h.post("/zones/assign", ["name": "Halves"]).status == 400)
    }

    @Test func edgeSnappingIsStoredAsAnEmptyAssignment() {
        let h = RouterHarness()
        #expect(h.post("/zones/assign", ["screen": 0, "name": "edge"]).status == 200)
        #expect(h.store.config.zones(forKeys: ScreenIdentity.keys(forIndex: 0)).isEmpty)
    }

    @Test func deletingAZoneSetAlsoClearsItsAssignments() {
        let h = RouterHarness()
        let zones: [[String: Any]] = [["x": 0, "y": 0, "w": 1, "h": 1]]
        _ = h.post("/zones/save", ["name": "solo", "zones": zones, "screen": 0])
        #expect(h.store.config.screenZoneSets.values.contains("solo"))

        #expect(h.post("/zones/delete", ["name": "solo"]).status == 200)
        #expect(h.store.config.zoneSets["solo"] == nil)
        #expect(!h.store.config.screenZoneSets.values.contains("solo"))
        #expect(h.post("/zones/delete", ["name": "solo"]).status == 404)
    }

    @Test func renamingAWorkspaceKeepsItsContentsAndBehavior() {
        let h = RouterHarness()
        _ = h.post("/workspaces/save", ["name": "work", "items": [sampleItem], "move_existing": false])
        #expect(h.post("/workspaces/rename", ["from": "work", "to": "review"]).status == 200)
        #expect(h.store.config.workspaces["work"] == nil)
        #expect(h.store.config.workspaces["review"]?.moveExisting == false)
        #expect(h.post("/workspaces/rename", ["from": "work", "to": "x"]).status == 404)
    }

    @Test func renamingOntoAnExistingWorkspaceIsRejected() {
        let h = RouterHarness()
        _ = h.post("/workspaces/save", ["name": "a", "items": [sampleItem]])
        _ = h.post("/workspaces/save", ["name": "b", "items": [sampleItem]])
        #expect(h.post("/workspaces/rename", ["from": "a", "to": "b"]).status == 409)
        #expect(h.store.config.workspaces["a"] != nil)
        #expect(h.store.config.workspaces["b"] != nil)
        #expect(h.post("/workspaces/rename", ["from": "a", "to": "a"]).status == 200)
    }

    @Test func renamingNeedsBothNames() {
        let h = RouterHarness()
        #expect(h.post("/workspaces/rename", ["from": "a"]).status == 400)
        #expect(h.post("/workspaces/rename", ["to": "b"]).status == 400)
    }
}
