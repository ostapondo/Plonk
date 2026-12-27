import Foundation
import Testing

@testable import plonk

struct ConfigTests {

    private func decode(_ json: String) throws -> Config {
        try Config.decode(Data(json.utf8))
    }

    @Test func emptyJSONYieldsDefaults() throws {
        let config = try decode("{}")
        #expect(config.hotkeysEnabled)
        #expect(config.dragSnapEnabled)
        #expect(config.zonesRequireShift)
        #expect(config.zonesModifier == "shift")
        #expect(config.awakeAllowOnBattery)
        #expect(!config.awakeAutoWhileCharging)
        #expect(config.awakeKeepDisplayOn)
        #expect(config.awakeTimeoutMinutes == 0)
        #expect(!config.awakeRequested)
        #expect(config.awakeSessionEnd == nil)
        #expect(!config.handleRectangleURLs)
        #expect(config.workspaces.isEmpty)
        #expect(config.zoneSets.isEmpty)
    }

    @Test func oldConfigWithoutNewKeysStillDecodes() throws {
        let config = try decode(#"{"hotkeysEnabled": false, "layouts": {}}"#)
        #expect(!config.hotkeysEnabled)
        #expect(config.zonesModifier == "shift")
    }

    // MARK: - Workspaces

    @Test func savedLayoutsBecomeWorkspaces() throws {
        let config = try decode(
            #"""
            {"layouts": {"work": [
                {"app": "Safari", "x": 0, "y": 0, "w": 0.5, "h": 1},
                {"app": "Terminal", "screen": 1, "x": 0.5, "y": 0, "w": 0.5, "h": 1}
            ]}}
            """#)
        let work = try #require(config.workspaces["work"])
        #expect(work.items.count == 2)
        #expect(work.items[0].app == "Safari")
        #expect(work.items[1].screen == 1)
        // Nothing to launch from, but the arrangement is intact.
        #expect(work.items[0].bundleID == nil)
        #expect(work.moveExisting)
    }

    @Test func migratedConfigStopsWritingTheOldKey() throws {
        let config = try decode(#"{"layouts": {"work": [{"app": "Safari", "x": 0, "y": 0, "w": 1, "h": 1}]}}"#)
        let json = try #require(String(data: JSONEncoder().encode(config), encoding: .utf8))
        #expect(json.contains("\"workspaces\""))
        #expect(!json.contains("\"layouts\""))
    }

    @Test func workspacesWinOverALeftoverLayoutsKey() throws {
        let config = try decode(
            #"""
            {"layouts": {"old": [{"app": "Safari", "x": 0, "y": 0, "w": 1, "h": 1}]},
             "workspaces": {"new": {"items": [{"app": "Mail", "x": 0, "y": 0, "w": 1, "h": 1}]}}}
            """#)
        #expect(config.workspaces.keys.sorted() == ["new"])
    }

    @Test func workspaceRoundTripKeepsLaunchDetails() throws {
        var config = Config()
        config.workspaces["work"] = Workspace(
            items: [
                WorkspaceItem(
                    app: "Visual Studio Code", bundleID: "com.microsoft.VSCode",
                    bundlePath: "/Applications/Visual Studio Code.app",
                    windowIndex: 1, screen: 0, screenUUID: "uuid-1",
                    x: 0, y: 0, w: 0.5, h: 1, minimized: true,
                    urls: ["~/Projects/plonk"], args: ["--new-window"])
            ], moveExisting: false)
        let decoded = try Config.decode(JSONEncoder().encode(config))
        let item = try #require(decoded.workspaces["work"]?.items.first)
        #expect(item.bundleID == "com.microsoft.VSCode")
        #expect(item.windowIndex == 1)
        #expect(item.screenUUID == "uuid-1")
        #expect(item.minimized == true)
        #expect(item.urls == ["~/Projects/plonk"])
        #expect(item.args == ["--new-window"])
        #expect(decoded.workspaces["work"]?.moveExisting == false)
    }

    @Test func roundTripPreservesValues() throws {
        var config = Config()
        config.zonesModifier = "option"
        config.zoneSets["Mine"] = [ZoneRect(0, 0, 0.5, 1)]
        config.screenZoneSets["0"] = "Mine"
        config.awakeTimeoutMinutes = 30
        let data = try JSONEncoder().encode(config)
        let decoded = try Config.decode(data)
        #expect(decoded.zonesModifier == "option")
        #expect(decoded.screenZoneSets["0"] == "Mine")
        #expect(decoded.zoneSets["Mine"]?.count == 1)
        #expect(decoded.awakeTimeoutMinutes == 30)
    }

    @Test func awakeSessionSurvivesARoundTrip() throws {
        var config = Config()
        config.awakeRequested = true
        config.awakeSessionEnd = 1_800_000_000
        let decoded = try Config.decode(JSONEncoder().encode(config))
        #expect(decoded.awakeRequested)
        #expect(decoded.awakeSessionEnd == 1_800_000_000)
    }

    // MARK: - Zone assignment

    @Test func unassignedScreenGetsDefaultSet() {
        let config = Config()
        #expect(
            config.zones(forKeys: ["uuid-1", "0"]).count == BuiltinZoneSets.all[BuiltinZoneSets.defaultName]?.count)
    }

    @Test func emptyAssignmentMeansEdgeSnapping() {
        var config = Config()
        config.screenZoneSets["uuid-1"] = ""
        #expect(config.zones(forKeys: ["uuid-1", "0"]).isEmpty)
    }

    @Test func customSetWinsOverBuiltinName() {
        var config = Config()
        config.zoneSets["Halves"] = [ZoneRect(0, 0, 1, 1)]
        config.screenZoneSets["uuid-1"] = "Halves"
        #expect(config.zones(forKeys: ["uuid-1"]).count == 1)
    }

    @Test func unknownSetNameYieldsNoZones() {
        var config = Config()
        config.screenZoneSets["uuid-1"] = "does-not-exist"
        #expect(config.zones(forKeys: ["uuid-1"]).isEmpty)
    }

    @Test func indexKeyStillResolvesForOlderConfigs() {
        var config = Config()
        config.screenZoneSets["0"] = "Quarters"
        #expect(config.zoneAssignment(forKeys: ["uuid-1", "0"]) == "Quarters")
        #expect(config.zones(forKeys: ["uuid-1", "0"]).count == 4)
    }

    @Test func uuidKeyWinsOverStaleIndexKey() {
        var config = Config()
        config.screenZoneSets["0"] = "Quarters"
        config.screenZoneSets["uuid-1"] = "Thirds"
        #expect(config.zoneAssignment(forKeys: ["uuid-1", "0"]) == "Thirds")
    }

    @Test func assigningClearsEveryStaleKeyForThatScreen() {
        var config = Config()
        config.screenZoneSets["0"] = "Quarters"
        config.assignZoneSet("Thirds", forKeys: ["uuid-1", "0"])
        #expect(config.screenZoneSets["uuid-1"] == "Thirds")
        #expect(config.screenZoneSets["0"] == nil)
    }

    @Test func assigningNilRestoresTheDefaultSet() {
        var config = Config()
        config.assignZoneSet("Thirds", forKeys: ["uuid-1", "0"])
        config.assignZoneSet(nil, forKeys: ["uuid-1", "0"])
        #expect(config.zoneAssignment(forKeys: ["uuid-1", "0"]) == nil)
    }

    @Test func forgettingASetDropsItsAssignments() {
        var config = Config()
        config.zoneSets["Mine"] = [ZoneRect(0, 0, 1, 1)]
        config.assignZoneSet("Mine", forKeys: ["uuid-1"])
        config.forgetZoneSet(named: "Mine")
        #expect(config.zoneSets["Mine"] == nil)
        #expect(config.screenZoneSets.isEmpty)
    }
}
