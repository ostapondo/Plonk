import Foundation

func desktopTool(_ arguments: [String]) throws {
    switch arguments.first {
    case "preflight", "request-permissions":
        try systemInputPermission(request: arguments.first == "request-permissions")
    default:
        try screenshotTool(arguments)
    }
}

func permissionChecks(in directory: URL, checksSystemInput: Bool, request: Bool = false) throws {
    try checkSession()
    var failures: [String] = []
    if checksSystemInput {
        do {
            let report = try LaunchServices.driver([request ? "request-permissions" : "preflight"],
                                                   log: directory.appendingPathComponent("driver-permissions.log"))
            if !report.isEmpty { print(report) }
        } catch {
            failures.append(String(describing: error))
        }
    }
    do {
        try LaunchServices.screenRecording(log: directory.appendingPathComponent("app-permissions.log"), request: request)
    } catch {
        failures.append(String(describing: error))
    }
    try require(failures.isEmpty, failures.joined(separator: "\n"))
}

func run(_ arguments: [String]) throws -> Int32 {
    if arguments.first == "desktop-command", arguments.count >= 3 {
        var status: Int32 = 0
        do {
            try desktopTool(Array(arguments.dropFirst(2)))
        } catch {
            fputs("\(error)\n", stderr)
            status = 2
        }
        fflush(stdout)
        fflush(stderr)
        try Data(String(status).utf8).write(to: URL(fileURLWithPath: arguments[1]), options: .atomic)
        return status
    }
    if let command = arguments.first, ["window", "check-image"].contains(command) {
        try desktopTool(arguments)
        return 0
    }
    if arguments == ["permissions"] || arguments == ["request-permissions"] {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("plonk-e2e-permissions-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        try permissionChecks(in: directory, checksSystemInput: true, request: arguments == ["request-permissions"])
        return 0
    }

    let selection = arguments.first ?? "smoke"
    var results = TestRun.build.appendingPathComponent("results")
    if arguments.count > 1 {
        try require(arguments.count == 3 && arguments[1] == "--results",
                    "Usage: ./scripts/test-e2e.sh [smoke|desktop|all|case ID] [--results directory]")
        results = URL(fileURLWithPath: arguments[2]).standardizedFileURL.resolvingSymlinksInPath()
    }
    let plansFile = TestRun.root.appendingPathComponent("App/Tests/E2E/plans.json")
    let plans = try JSONDecoder().decode([String: [String]].self, from: Data(contentsOf: plansFile))
    guard let smoke = plans["smoke"], let desktop = plans["desktop"],
          Set(smoke + desktop) == Set(Cases.all.keys), (smoke + desktop).count == Cases.all.count else {
        throw E2EFailure("The test plans and case implementations disagree")
    }
    let names = selection == "all" ? smoke + desktop : plans[selection] ?? [selection]
    try require(names.allSatisfy { Cases.all[$0] != nil }, "Unknown case or plan '\(selection)'. Use --list")
    let report = try Report(parent: results, selection: selection, names: names)

    let lockURL = FileManager.default.temporaryDirectory.appendingPathComponent("plonk-e2e-\(getuid()).lock")
    let lock = open(lockURL.path, O_CREAT | O_NOFOLLOW | O_CLOEXEC | O_RDWR, 0o600)
    defer { if lock >= 0 { close(lock) } }
    do {
        try require(lock >= 0 && flock(lock, LOCK_EX | LOCK_NB) == 0, "Could not lock the local Plonk E2E session")
        try require((try? portIsFree()) == true, "The E2E port \(API.port) is already in use")
    } catch {
        for name in names { report.record(name, seconds: 0, phase: "environment", error: error) }
        try report.write()
        throw error
    }

    var exitCode: Int32 = 0
    for name in names {
        let testCase = Cases.all[name]!
        let usesDesktop = desktop.contains(name)
        print("RUN  \(name)")
        let began = ProcessInfo.processInfo.systemUptime
        let folder = report.directory.appendingPathComponent(name, isDirectory: true)
        var phase = "setup"
        var run: TestRun?
        var problem: Error?
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
            if usesDesktop { try permissionChecks(in: folder, checksSystemInput: !testCase.hotkeys.isEmpty) }
            let test = try TestRun(directory: folder, desktop: usesDesktop, hotkeys: testCase.hotkeys)
            run = test
            try test.start()
            phase = "assertion"
            try testCase.run(test)
        } catch {
            problem = error
        }
        do {
            try run?.close()
        } catch {
            print("CLEANUP \(name): \(error)")
            if problem == nil { problem = error }
            exitCode = 2
            phase = "cleanup"
        }
        if let problem {
            print("FAIL \(name) (\(phase)): \(problem)")
            exitCode = max(exitCode, phase == "assertion" ? 1 : 2)
        } else {
            print("PASS \(name)")
        }
        report.record(name, seconds: ProcessInfo.processInfo.systemUptime - began, phase: phase, error: problem)
        try report.write()
    }
    return exitCode
}

func portIsFree() throws -> Bool {
    let socketFD = socket(AF_INET, SOCK_STREAM, 0)
    guard socketFD >= 0 else { throw E2EFailure("Could not open a local socket") }
    defer { close(socketFD) }
    var address = sockaddr_in()
    address.sin_family = sa_family_t(AF_INET)
    address.sin_port = in_port_t(API.port).bigEndian
    address.sin_addr.s_addr = inet_addr("127.0.0.1")
    return withUnsafePointer(to: &address) {
        $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
            connect(socketFD, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) != 0 && errno == ECONNREFUSED
        }
    }
}

do {
    exit(try run(Array(CommandLine.arguments.dropFirst())))
} catch {
    fputs("E2E setup: \(error)\n", stderr)
    exit(2)
}
