import Foundation

enum WorkspaceCases {
    static func persist(_ run: TestRun) throws {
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
}
