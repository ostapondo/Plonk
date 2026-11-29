import Foundation

final class TestRun {
    static let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    static let build = root.appendingPathComponent(".build/e2e")
    static let app = build.appendingPathComponent("PlonkE2E.app/Contents/MacOS/plonk")
    static let driver = build.appendingPathComponent("plonk-e2e")

    let directory: URL
    let output: URL
    let api: API
    let profile: URL
    private(set) var process: Process?

    init(directory: URL, desktopInput: Bool) throws {
        self.directory = directory
        output = directory.appendingPathComponent("output", isDirectory: true)
        let files = FileManager.default
        try files.createDirectory(at: output, withIntermediateDirectories: true)
        profile = files.temporaryDirectory.appendingPathComponent("plonk-e2e-profile-" + UUID().uuidString)
        api = API(tokenFile: profile.appendingPathComponent("token"))
        let config: [String: Any] = [
            "updateCheckAutomatically": false,
            "hotkeysEnabled": desktopInput,
            "hotkeys": ["captureRegion": "control+option+shift+command+9"],
            "dragSnapEnabled": false,
            "rectangleOfferSettled": true,
            "restoreZonesOnScreenChange": false,
            "restoreEveryWindowOnScreenChange": false,
            "shotFolder": output.path,
            "shotCopyToClipboard": false,
        ]
        let configData = try JSONSerialization.data(withJSONObject: config)
        try files.createDirectory(at: profile, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        do {
            try configData.write(to: profile.appendingPathComponent("config.json"))
        } catch {
            try? files.removeItem(at: profile)
            throw error
        }
    }

    func close() throws {
        if let process { Self.stop(process) }
        try FileManager.default.removeItem(at: profile)
    }

    func start() throws {
        let files = FileManager.default
        try require(files.isExecutableFile(atPath: Self.app.path), "Run './scripts/test-e2e.sh build' first")
        let appLog = directory.appendingPathComponent("app.log")
        let app = try Self.launch(Self.app, args: [], log: appLog, environment: [
            "PLONK_E2E_PROFILE": profile.path, "TMPDIR": profile.path,
        ])
        process = app
        var ready = false
        try waitFor("the app to accept its profile's API token (see app.log)", timeout: 25) {
            if !app.isRunning { return true }
            guard files.fileExists(atPath: api.tokenFile.path) else { return false }
            ready = (try? api.request("/update/state", timeout: 1))?["phase"] is String
            return ready
        }
        if !ready {
            throw E2EFailure("App exited with \(app.terminationStatus). See app.log")
        }
    }

    func restart() throws {
        if let process { Self.stop(process) }
        try start()
    }

    func note(_ message: String) throws {
        if message.isEmpty { return }
        print("  \(message)")
        let log = try Self.openLog(directory.appendingPathComponent("steps.log"))
        defer { try? log.close() }
        try log.write(contentsOf: Data((message + "\n").utf8))
    }

    func invokeDriver(_ arguments: [String]) throws -> String {
        try Self.invoke(Self.driver, arguments, log: directory.appendingPathComponent("driver.log"))
    }

    func fixture(title: String, ready: URL) throws -> Process {
        try Self.launch(Self.driver, args: ["window", title, ready.path], log: directory.appendingPathComponent("fixture.log"))
    }

    static func invoke(_ executable: URL, _ args: [String], log: URL) throws -> String {
        let process = try launch(executable, args: args, log: log)
        defer { stop(process) }
        try waitFor("\(executable.lastPathComponent) \(args[0]) to exit", timeout: 40) { !process.isRunning }
        let output = try String(contentsOf: log, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
        try require(process.terminationStatus == 0,
                    "\(executable.lastPathComponent) exited with \(process.terminationStatus): \(output)")
        return output
    }

    static func launch(_ executable: URL, args: [String], log: URL, environment: [String: String] = [:]) throws -> Process {
        let handle = try openLog(log)
        defer { try? handle.close() }
        let process = Process()
        process.executableURL = executable
        process.arguments = args
        process.environment = ProcessInfo.processInfo.environment.merging(environment) { _, testValue in testValue }
        process.standardOutput = handle
        process.standardError = handle
        try process.run()
        return process
    }

    static func stop(_ process: Process) {
        guard process.isRunning else { return }
        process.terminate()
        do {
            try waitFor("child to terminate", timeout: 3) { !process.isRunning }
        } catch {
            if process.isRunning { kill(process.processIdentifier, SIGKILL) }
            process.waitUntilExit()
        }
    }

    private static func openLog(_ url: URL) throws -> FileHandle {
        if !FileManager.default.fileExists(atPath: url.path) {
            try Data().write(to: url)
        }
        let handle = try FileHandle(forWritingTo: url)
        try handle.seekToEnd()
        return handle
    }
}
