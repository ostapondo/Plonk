import Foundation

enum LaunchServices {
    static func screenRecording(log: URL, request: Bool) throws {
        let flag = request ? "--request-desktop-permissions" : "--desktop-permissions"
        let report = try launch(TestRun.appBundle, arguments: [flag], log: log)
        if !request {
            try require(report.contains("Plonk E2E Screen Recording: granted"),
                        report.isEmpty ? "The test app did not report its Screen Recording status" : report)
        }
        if !report.isEmpty { print(report) }
    }

    static func driver(_ arguments: [String], log: URL) throws -> String {
        let status = log.appendingPathExtension("status")
        let report = try launch(TestRun.driverBundle, arguments: ["desktop-command", status.path] + arguments, log: log)
        let exitStatus = try? String(contentsOf: status, encoding: .utf8)
        try require(exitStatus == "0", report.isEmpty ? "The desktop driver did not complete" : report)
        return report
    }

    private static func launch(_ bundle: URL, arguments: [String], log: URL) throws -> String {
        // LaunchServices starts an independent app with its own TCC identity.
        let open = URL(fileURLWithPath: "/usr/bin/open")
        try Data().write(to: log)
        _ = try TestRun.invoke(open, [
            "-n", "-g", "-W", "--stdout", log.path, "--stderr", log.path, bundle.path, "--args",
        ] + arguments, log: log.appendingPathExtension("launcher"))
        return try String(contentsOf: log, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
