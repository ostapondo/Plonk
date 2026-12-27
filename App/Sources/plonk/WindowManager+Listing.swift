import AppKit
import ApplicationServices

extension WindowManager {

    /// Every window Plonk can address, with its frame and title, excluding
    /// Plonk's own. Several AX round trips per window, so callers should not
    /// do this per event.
    ///
    /// The order is AX's, which is front-to-back and therefore changes the
    /// moment anything is raised. Anything that walks this list more than once
    /// has to impose its own order first.
    func allWindows() -> [(app: NSRunningApplication, window: AXUIElement, frame: CGRect, title: String)] {
        allWindows(of: runningApps())
    }

    /// The same, for these apps only, so a caller that would skip an app can
    /// skip asking it anything.
    func allWindows(of apps: [NSRunningApplication])
        -> [(app: NSRunningApplication, window: AXUIElement, frame: CGRect, title: String)]
    {
        let ownPID = ProcessInfo.processInfo.processIdentifier
        var result: [(NSRunningApplication, AXUIElement, CGRect, String)] = []
        for app in apps where app.processIdentifier != ownPID {
            for win in WindowAccess.windows(of: app.processIdentifier) where !WindowAccess.isMinimized(win) {
                guard let f = frame(ofWindow: win) else { continue }
                result.append((app, win, f, WindowAccess.title(of: win)))
            }
        }
        return result
    }
}
