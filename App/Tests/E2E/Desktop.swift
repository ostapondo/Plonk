import AppKit
import ApplicationServices
import Carbon.HIToolbox
import ImageIO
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

func showFixture(title: String, readyPath: String) throws {
    let app = NSApplication.shared
    app.setActivationPolicy(.regular)
    app.finishLaunching()
    let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 480, height: 300),
                          styleMask: [.titled], backing: .buffered, defer: false)
    window.title = title
    window.backgroundColor = NSColor(srgbRed: 0.2, green: 0.75, blue: 0.85, alpha: 1)
    window.center()
    window.makeKeyAndOrderFront(nil)
    try waitFor("fixture to be visible to WindowServer") {
        let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]]
        return windows?.contains { $0[kCGWindowNumber as String] as? Int == window.windowNumber } == true
    }
    let expected = [
        "width": Int((window.frame.width * window.backingScaleFactor).rounded()),
        "height": Int((window.frame.height * window.backingScaleFactor).rounded()),
    ]
    let metadata = try JSONSerialization.data(withJSONObject: expected)
    try metadata.write(to: URL(fileURLWithPath: readyPath), options: .atomic)
    withExtendedLifetime(window) { app.run() }
}

func checkImage(path: String, width: Int, height: Int) throws {
    let url = URL(fileURLWithPath: path)
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          CGImageSourceGetType(source) as String? == "public.png",
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
        throw DesktopFailure("Could not decode the exported PNG")
    }
    guard abs(image.width - width) <= 2, abs(image.height - height) <= 2 else {
        throw DesktopFailure("Expected about \(width) × \(height) px, got \(image.width) × \(image.height) px")
    }
    guard let patch = image.cropping(to: CGRect(x: image.width / 2, y: image.height / 2, width: 1, height: 1)),
          let space = CGColorSpace(name: CGColorSpace.sRGB) else {
        throw DesktopFailure("Could not sample the middle of the exported PNG")
    }
    var pixel = [UInt8](repeating: 0, count: 4)
    try pixel.withUnsafeMutableBytes { buffer in
        guard let context = CGContext(data: buffer.baseAddress, width: 1, height: 1, bitsPerComponent: 8,
                                      bytesPerRow: 4, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw DesktopFailure("Could not create a pixel context")
        }
        context.draw(patch, in: CGRect(x: 0, y: 0, width: 1, height: 1))
    }
    guard pixel[0] < 105, pixel[1] > 145, pixel[2] > 170, pixel[3] == 255 else {
        throw DesktopFailure("The capture center does not show the cyan fixture: \(pixel)")
    }
    print("PNG \(image.width) × \(image.height) px, center sRGB(A) \(pixel)")
}

func cancelRegion(pid: pid_t) throws {
    func overlayIsVisible() -> Bool {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        let windows = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] ?? []
        let level = Int(CGWindowLevelForKey(.screenSaverWindow))
        return windows.contains {
            $0[kCGWindowOwnerPID as String] as? pid_t == pid && $0[kCGWindowLayer as String] as? Int == level
        }
    }
    func press(_ key: Int, flags: CGEventFlags = []) throws {
        for down in [true, false] {
            guard let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(key), keyDown: down) else {
                throw DesktopFailure("Could not create a keyboard event")
            }
            event.flags = flags
            event.post(tap: .cghidEventTap)
        }
    }
    try checkSession()
    guard CGPreflightPostEventAccess() else { throw DesktopFailure("Desktop driver cannot post events") }
    guard !overlayIsVisible() else { throw DesktopFailure("A region overlay was already visible") }
    for attempt in 1...2 {
        try press(kVK_ANSI_9, flags: [.maskControl, .maskAlternate, .maskShift, .maskCommand])
        try waitFor("region overlay to appear") { overlayIsVisible() }
        try press(kVK_Escape)
        try waitFor("Escape to dismiss the overlay") { !overlayIsVisible() }
        print("Attempt \(attempt): region overlay opened and closed")
    }
}

func desktopTool(_ args: [String]) throws {
    switch args.first {
    case "preflight":
        try checkSession()
        let events = CGPreflightPostEventAccess()
        print("Desktop driver system input: \(events ? "granted" : "missing")")
        if !events { throw DesktopFailure("Grant Accessibility to the signed desktop driver or its launching app") }
    case "request-permissions":
        try checkSession()
        _ = CGRequestPostEventAccess()
    case "window" where args.count == 3:
        try showFixture(title: args[1], readyPath: args[2])
    case "check-image" where args.count == 4:
        guard let width = Int(args[2]), let height = Int(args[3]) else {
            throw DesktopFailure("Invalid expected dimensions")
        }
        try checkImage(path: args[1], width: width, height: height)
    case "cancel-region" where args.count == 2:
        guard let pid = pid_t(args[1]) else { throw DesktopFailure("Missing Plonk PID") }
        try cancelRegion(pid: pid)
    default:
        throw DesktopFailure("Unknown desktop driver command")
    }
}
