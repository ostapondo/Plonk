import Foundation

struct LaunchStatus: Identifiable {
    enum State: Equatable {
        case pending
        case launching
        case waiting
        case placed
        case skipped(String)
        case failed(String)
    }

    let id: Int
    let app: String
    let bundlePath: String?
    var state: State = .pending

    var isFailure: Bool {
        if case .failed = state { return true }
        return false
    }

    var isSettled: Bool {
        switch state {
        case .pending, .launching, .waiting: return false
        case .placed, .skipped, .failed: return true
        }
    }

    var asDict: [String: Any] {
        var result: [String: Any] = ["app": app]
        switch state {
        case .placed:
            result["ok"] = true
        case .skipped(let why):
            result["ok"] = true
            result["skipped"] = why
        case .failed(let why):
            result["ok"] = false
            result["error"] = why
        case .pending, .launching, .waiting:
            result["ok"] = false
            result["error"] = "launch did not finish"
        }
        return result
    }
}
