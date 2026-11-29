enum Cases {
    struct Entry {
        let run: (TestRun) throws -> Void
        var hotkeys: [String: String] = [:]
    }

    static let all: [String: Entry] = [
        "control.startup": Entry(run: ControlCases.startup),
        "workspace.persist": Entry(run: WorkspaceCases.persist),
        "shot.capture-window": Entry(run: ScreenshotCases.captureWindow),
        "shot.cancel-region": ScreenshotCases.cancelRegion,
    ]
}
