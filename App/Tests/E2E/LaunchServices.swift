import Foundation

enum LaunchServices {
    static func screenRecording(log: URL, request: Bool) throws {
        let flag = request ? "--request-desktop-permissions" : "--desktop-permissions"
        try launch(TestRun.appBundle, arguments: [flag], log: log)
        let prefix = "Plonk E2E Screen Recording: "
        var permission = ""
        try waitFor("Plonk E2E to report Screen Recording permission", timeout: 40) {
            guard let output = try? String(contentsOf: log, encoding: .utf8),
                  let line = output.split(separator: "\n").first(where: { $0.hasPrefix(prefix) }) else { return false }
            permission = String(line.dropFirst(prefix.count))
            return permission == "granted" || permission == "missing"
        }
        if !request {
            try require(permission == "granted", prefix + permission)
        }
        print(prefix + permission)
    }

    static func driver(_ arguments: [String], log: URL) throws -> String {
        let status = log.appendingPathExtension("status")
        try launch(TestRun.driverBundle, arguments: ["desktop-command", status.path] + arguments, log: log)
        try waitFor("desktop driver to report its result (see \(log.lastPathComponent))", timeout: 45) {
            FileManager.default.fileExists(atPath: status.path)
        }
        let report = try String(contentsOf: log, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
        let exitStatus = try String(contentsOf: status, encoding: .utf8)
        try require(exitStatus == "0", report.isEmpty ? "The desktop driver did not complete" : report)
        return report
    }

    private static func launch(_ bundle: URL, arguments: [String], log: URL) throws {
        // A short permission check can finish before open -W starts waiting.
        let open = URL(fileURLWithPath: "/usr/bin/open")
        try Data().write(to: log)
        _ = try TestRun.invoke(open, [
            "-n", "-g", "--stdout", log.path, "--stderr", log.path, bundle.path, "--args",
        ] + arguments, log: log.appendingPathExtension("launcher"))
    }
}
