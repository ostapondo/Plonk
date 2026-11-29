import Foundation

final class Report {
    let directory: URL
    let suite = XMLElement(name: "testsuite")

    init(parent: URL, selection: String, names: [String]) throws {
        directory = parent.appendingPathComponent("run-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let environment: [String: Any] = [
            "macOS": ProcessInfo.processInfo.operatingSystemVersionString,
            "selection": selection,
            "cases": names,
            "checkout": ProcessInfo.processInfo.environment["PLONK_E2E_REVISION"] ?? "unknown",
        ]
        let data = try JSONSerialization.data(withJSONObject: environment, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: directory.appendingPathComponent("environment.json"))
        print("E2E results: \(directory.path)")
    }

    func record(_ name: String, seconds: TimeInterval, phase: String? = nil, error: Error? = nil) {
        let result = XMLElement(name: "testcase")
        result.setAttributesWith(["name": name, "classname": "plonk-e2e", "time": String(format: "%.3f", seconds)])
        if let phase, let error {
            let problem = XMLElement(name: phase == "assertion" ? "failure" : "error")
            problem.setAttributesWith(["type": phase, "message": String(describing: error)])
            result.addChild(problem)
        }
        suite.addChild(result)
    }

    func write() throws {
        let results = suite.elements(forName: "testcase")
        suite.setAttributesWith([
            "name": "plonk-e2e",
            "tests": String(results.count),
            "failures": String(results.flatMap { $0.elements(forName: "failure") }.count),
            "errors": String(results.flatMap { $0.elements(forName: "error") }.count),
        ])
        let document = XMLDocument(rootElement: suite)
        document.version = "1.0"
        document.characterEncoding = "UTF-8"
        try document.xmlData(options: [.nodePrettyPrint]).write(to: directory.appendingPathComponent("junit.xml"))
    }
}
