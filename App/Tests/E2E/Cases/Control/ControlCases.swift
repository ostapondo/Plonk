import Foundation

enum ControlCases {
    static func startup(_ run: TestRun) throws {
        try run.note("Read app liveness and the update setting from the seeded profile")
        let liveness = try run.api.request("/ping", authenticated: false)
        try require(liveness["ok"] as? Bool == true && liveness["app"] as? String == "Plonk",
                    "Unexpected liveness response")
        let settings = try run.api.request("/update/state")
        try require(settings["automatic"] as? Bool == false, "The app did not load the profile's update setting")
    }
}
