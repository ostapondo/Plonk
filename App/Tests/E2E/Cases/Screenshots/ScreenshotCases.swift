import Foundation

enum ScreenshotCases {
    static let cancelRegion = Cases.Entry(
        run: cancelRegionWithEscape,
        hotkeys: ["captureRegion": "control+option+shift+command+9"]
    )

    static func captureWindow(_ run: TestRun) throws {
        let title = "Plonk E2E " + UUID().uuidString
        let ready = run.directory.appendingPathComponent("window.json")
        let image = run.output.appendingPathComponent("capture.png")
        try run.note("Open the fixture window \(title)")
        let fixture = try TestRun.launch(TestRun.driver, args: ["window", title, ready.path],
                                         log: run.directory.appendingPathComponent("fixture.log"))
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
        let inspected = try TestRun.invoke(TestRun.driver, ["check-image", image.path, String(width), String(height)],
                                           log: run.directory.appendingPathComponent("driver.log"))
        try run.note(inspected)
    }

    private static func cancelRegionWithEscape(_ run: TestRun) throws {
        guard let pid = run.appPID else { throw E2EFailure("Plonk is not running") }
        try run.note("Open and cancel region capture twice with real system key events")
        try run.note(LaunchServices.driver(["cancel-region", String(pid)], log: run.directory.appendingPathComponent("driver.log")))
        let files = try FileManager.default.contentsOfDirectory(atPath: run.output.path)
        try require(files.isEmpty, "Cancel wrote a screenshot file")
    }
}
