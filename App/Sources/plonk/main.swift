import AppKit

#if PLONK_E2E
import ApplicationServices

if CommandLine.arguments.contains("--desktop-permissions") {
    let screen = CGPreflightScreenCaptureAccess()
    print("Plonk E2E Screen Recording: \(screen ? "granted" : "missing")")
    exit(screen ? 0 : 2)
}
if CommandLine.arguments.contains("--request-desktop-permissions") {
    _ = CGRequestScreenCaptureAccess()
    exit(0)
}
_ = E2EProfile.supportDirectory
#endif

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
EditMenu.install(on: app)
app.run()
