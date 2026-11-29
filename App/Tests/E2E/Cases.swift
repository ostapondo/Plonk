import Foundation

enum Cases {
    static let all: [String: (TestRun) throws -> Void] = [
        "control.startup": controlStartup,
        "workspace.persist": workspacePersists,
        "shot.capture-window": captureWindow,
        "shot.cancel-region": cancelRegion,
    ]

    static func controlStartup(_ run: TestRun) throws {
        try run.note("Read app liveness and the update setting from the seeded profile")
        let liveness = try run.api.request("/ping", authenticated: false)
        try require(liveness["ok"] as? Bool == true && liveness["app"] as? String == "Plonk",
                    "Unexpected liveness response")
        let settings = try run.api.request("/update/state")
        try require(settings["automatic"] as? Bool == false, "The app did not load the profile's update setting")
    }

    static func workspacePersists(_ run: TestRun) throws {
        let name = "E2E-" + UUID().uuidString
        let app = "Plonk E2E Fixture"
        let frame = ["x": 0.125, "y": 0.25, "w": 0.5, "h": 0.5]
        try run.note("Save workspace \(name) with one explicitly supplied window")
        let saved = try run.api.request("/workspaces/save", sending: [
            "name": name, "items": [["app": app, "frame": frame]], "move_existing": false,
        ])
        try require(saved["saved"] as? String == name && saved["items"] as? Int == 1, "Wrong workspace save receipt")

        try run.note("Restart the signed app and read the saved workspace")
        try run.restart()
        let state = try run.api.request("/state")
        guard let workspaces = state["workspaces"] as? [String: [String: Any]],
              let workspace = workspaces[name] else {
            throw E2EFailure("Workspace disappeared after restart")
        }
        try require(workspace["move_existing"] as? Bool == false, "Workspace launch option changed after restart")
        let items = workspace["items"] as? [[String: Any]] ?? []
        try require(items.count == 1 && items[0]["app"] as? String == app && items[0]["frame"] as? [String: Double] == frame,
                    "Saved window or its frame changed after restart")

        try run.note("Delete the saved workspace and read state again")
        let deleted = try run.api.request("/workspaces/delete", sending: ["name": name])
        try require(deleted["deleted"] as? String == name, "Wrong workspace deletion receipt")
        let after = try run.api.request("/state")
        guard let remaining = after["workspaces"] as? [String: Any] else {
            throw E2EFailure("State did not include the workspace list")
        }
        try require(remaining[name] == nil, "Deleted workspace is still listed")
    }

    static func captureWindow(_ run: TestRun) throws {
        let title = "Plonk E2E " + UUID().uuidString
        let ready = run.directory.appendingPathComponent("window.json")
        let image = run.output.appendingPathComponent("capture.png")
        try run.note("Open the fixture window \(title)")
        let fixture = try run.fixture(title: title, ready: ready)
        defer { TestRun.stop(fixture) }
        try waitFor("fixture window") { FileManager.default.fileExists(atPath: ready.path) || !fixture.isRunning }
        try require(fixture.isRunning, "The fixture quit before its first frame. See fixture.log")
        guard let dimensions = try JSONSerialization.jsonObject(with: Data(contentsOf: ready)) as? [String: Int],
              let width = dimensions["width"], let height = dimensions["height"] else {
            throw E2EFailure("Fixture did not report its pixel dimensions")
        }
        try run.note("Capture the window by title through /shot/capture")
        let captured = try run.api.request("/shot/capture", sending: [
            "mode": "app", "title_contains": title, "path": image.path, "clipboard": false,
        ])
        try require(captured["ok"] as? Bool == true && captured["path"] as? String == image.path,
                    "Capture returned a different file")
        try run.note("Inspect the written PNG dimensions and sample the fixture at its center")
        try run.note(run.invokeDriver(["check-image", image.path, String(width), String(height)]))
    }

    static func cancelRegion(_ run: TestRun) throws {
        guard let pid = run.appPID else { throw E2EFailure("Plonk is not running") }
        try run.note("Open and cancel region capture twice with real system key events")
        try run.note(LaunchServices.driver(["cancel-region", String(pid)], log: run.directory.appendingPathComponent("driver.log")))
        let files = try FileManager.default.contentsOfDirectory(atPath: run.output.path)
        try require(files.isEmpty, "Cancel wrote a screenshot file")
    }
}
