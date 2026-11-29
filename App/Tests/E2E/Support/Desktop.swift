import ApplicationServices
import Foundation
import SystemConfiguration

struct DesktopFailure: Error, CustomStringConvertible {
    let description: String

    init(_ description: String) { self.description = description }
}

func waitFor(_ description: String, timeout: TimeInterval = 10, until observe: () -> Bool) throws {
    let deadline = ProcessInfo.processInfo.systemUptime + timeout
    repeat {
        if observe() { return }
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.025))
    } while ProcessInfo.processInfo.systemUptime < deadline
    throw DesktopFailure("Timed out waiting for \(description)")
}

func checkSession() throws {
    var uid: uid_t = 0
    guard SCDynamicStoreCopyConsoleUser(nil, &uid, nil) != nil, uid == getuid(),
          let session = CGSessionCopyCurrentDictionary() as? [String: Any],
          session["CGSSessionScreenIsLocked"] as? Bool != true,
          CGDisplayPixelsWide(CGMainDisplayID()) >= 640 else {
        throw DesktopFailure("Start the runner in an unlocked macOS desktop session with a display")
    }
}

func systemInputPermission(request: Bool) throws {
    try checkSession()
    if request {
        _ = CGRequestPostEventAccess()
        return
    }
    let events = CGPreflightPostEventAccess()
    print("Desktop driver system input: \(events ? "granted" : "missing")")
    if !events { throw DesktopFailure("Grant Accessibility to PlonkE2EDriver.app") }
}
