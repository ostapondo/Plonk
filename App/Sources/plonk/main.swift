import AppKit

#if PLONK_E2E
import ApplicationServices

let requestsScreenRecording = CommandLine.arguments.contains("--request-desktop-permissions")
if requestsScreenRecording || CommandLine.arguments.contains("--desktop-permissions") {
    let screen = requestsScreenRecording ? CGRequestScreenCaptureAccess() : CGPreflightScreenCaptureAccess()
    print("Plonk E2E Screen Recording: \(screen ? "granted" : "missing")")
    exit(requestsScreenRecording || screen ? 0 : 2)
}
if let logPath = ProcessInfo.processInfo.environment["PLONK_E2E_LOG"] {
    let log = open(logPath, O_WRONLY | O_APPEND | O_NOFOLLOW)
    guard log >= 0 else { exit(2) }
    dup2(log, STDOUT_FILENO)
    dup2(log, STDERR_FILENO)
    close(log)
}
_ = E2EProfile.supportDirectory
#endif

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
EditMenu.install(on: app)
app.run()
