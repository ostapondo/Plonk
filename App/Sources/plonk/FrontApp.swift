import AppKit

/// The app the user is working in, as opposed to Plonk. Usually whatever is in
/// front; while one of Plonk's own windows is, the app that was before it.
final class FrontApp {
    private var last: NSRunningApplication?
    private var observer: NSObjectProtocol?

    init() {
        // The app already in front when Plonk starts never announces itself.
        last = NSWorkspace.shared.frontmostApplication.flatMap { Self.isOwn($0) ? nil : $0 }
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            if let app, !Self.isOwn(app) { self?.last = app }
        }
    }

    deinit {
        if let observer { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
    }

    var current: NSRunningApplication? {
        Self.choose(front: NSWorkspace.shared.frontmostApplication, last: last, isOwn: Self.isOwn) {
            !$0.isTerminated
        }
    }

    static func choose<App>(
        front: App?, last: App?, isOwn: (App) -> Bool, isRunning: (App) -> Bool
    ) -> App? {
        if let front, !isOwn(front) { return front }
        return last.flatMap { isRunning($0) ? $0 : nil }
    }

    private static func isOwn(_ app: NSRunningApplication) -> Bool {
        app.processIdentifier == ProcessInfo.processInfo.processIdentifier
    }
}
