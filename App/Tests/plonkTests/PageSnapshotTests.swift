import AppKit
import SwiftUI
import Testing

@testable import plonk

/// Draws a page of the main window into a PNG, without the app: the views are
/// the real ones, over a stub model and a default config. Runs only when asked:
///
///     PLONK_SNAPSHOT=/tmp/zones.png PLONK_PAGE=zones ./scripts/test.sh --filter PageSnapshotTests
///
/// `PLONK_SIZE` is the window, "1040x720"; `PLONK_THEME` is dark or light;
/// `PLONK_WARN=1` takes the permissions away; `PLONK_OFF` is a comma-separated
/// list of features to switch off; `PLONK_GLASS=1` draws Liquid Glass, which
/// puts a window behind all others for a moment.
/// `PLONK_SCREENS` is how many displays there are, 1 to 4, or "portrait" for
/// four with the upright one first. `PLONK_SET` is the zone set on the first:
/// "edge" for none, and a name Plonk does not ship makes a set with named
/// zones. `PLONK_TAB=shortcuts` opens the Zones page on its second tab,
/// and `PLONK_FULL=1` fills its lists and switches on what adds rows to it.
/// `PLONK_PAGE=a,b` draws several, putting the page's name in the file's.
///
/// Without `PLONK_GLASS=1`, what is behind the window is not in the picture: glass and the desktop blur
/// are composited by the window server, so a flat colour stands in for them.
@MainActor
struct PageSnapshotTests {
    nonisolated static let environment = ProcessInfo.processInfo.environment

    @Test(
        .enabled(
            if:
                PageSnapshotTests.environment["PLONK_SNAPSHOT"] != nil
                && PageSnapshotTests.environment["PLONK_SURFACE"] == nil))
    func draw() async throws {
        let environment = Self.environment
        let path = try #require(environment["PLONK_SNAPSHOT"])
        let size = (environment["PLONK_SIZE"] ?? "1040x720").split(separator: "x").compactMap { Double($0) }
        try #require(size.count == 2)
        let dark = environment["PLONK_THEME"] != "light"
        let pages = (environment["PLONK_PAGE"] ?? "home").split(separator: ",").map(String.init)
        for page in pages {
            let model = Self.model(environment)
            try #require(model.visiblePages.contains { $0.id == page })
            model.selectedPage = page
            let png = try await Self.png(
                of: MainWindowView(model: model), size: CGSize(width: size[0], height: size[1]), dark: dark,
                titled: true)
            var url = URL(fileURLWithPath: path)
            if pages.count > 1 {
                let name = url.deletingPathExtension().lastPathComponent
                url = url.deletingLastPathComponent().appendingPathComponent("\(name)-\(page).png")
            }
            try png.write(to: url)
        }
    }

    /// A desk with something in every place a page can show it.
    static func model(_ environment: [String: String]) -> AppModel {
        let model = AppModel()
        var config = Config()
        for name in ["Work", "Review", "Writing"] {
            config.workspaces[name] = Workspace(items: [
                WorkspaceItem(app: "Safari", screen: 0, x: 0, y: 0, w: 0.6, h: 1),
                WorkspaceItem(app: "Notes", screen: 0, x: 0.6, y: 0, w: 0.4, h: 1),
            ])
        }
        for id in (environment["PLONK_OFF"] ?? "").split(separator: ",") {
            Feature(rawValue: String(id)).map { config.setEnabled($0, false) }
        }
        config.appearance.liquidGlass = environment["PLONK_GLASS"] == "1"
        config.gettingStartedHidden = true
        if environment["PLONK_FULL"] == "1" {
            config.grabMoveEnabled = true
            config.zoneGap = 40
            config.appRules = [AppRule(app: "com.apple.Safari", zone: 2), AppRule(app: "steam", zone: 1)]
            config.excludedApps = ["com.apple.finder", "parallels"]
        }
        model.config = config
        model.settingsGroups = SettingsPages.groups
        model.settingsPages = SettingsPages.all.map { page in
            guard page.id == "zones", environment["PLONK_TAB"] == "shortcuts" else { return page }
            return SettingsPage(id: page.id, title: page.title, parent: page.parent) {
                AnyView(ZonesPage(model: $0, tab: .shortcuts))
            }
        }
        model.appVersion = "0.4.4"
        attachScreens(environment, to: model)
        model.connectedAgents = ["Claude Code", "Cursor"]
        model.supportedTextLanguages = ["en-US", "uk-UA"]
        for (action, hotkey) in config.resolvedHotkeys {
            model.hotkeyParts[action.rawValue] = hotkey.parts
            model.hotkeyDisplays[action.rawValue] = hotkey.display
        }
        let warned = environment["PLONK_WARN"] == "1"
        model.accessibilityGranted = !warned
        model.screenRecordingGranted = !warned
        if warned { model.apiWarning = String(localized: .warningApiDidNotStart) }
        return model
    }

    private static func attachScreens(_ environment: [String: String], to model: AppModel) {
        var screens: [(name: String, size: CGSize, set: String)] = [
            ("Studio Display", CGSize(width: 5120, height: 2880), "Priority"),
            ("Built-in Retina Display", CGSize(width: 1728, height: 1117), "Halves"),
            ("Ultrawide", CGSize(width: 3440, height: 1440), "Thirds"),
            ("Portrait", CGSize(width: 1080, height: 1920), "Quarters"),
        ]
        let wanted = environment["PLONK_SCREENS"] ?? "2"
        if wanted == "portrait" { screens.insert(screens.removeLast(), at: 0) }
        screens = Array(screens.prefix(Int(wanted) ?? screens.count))
        if let set = environment["PLONK_SET"] {
            screens[0].set = set == "edge" ? "" : set
            if set != "edge", BuiltinZoneSets.all[set] == nil {
                model.config.zoneSets[set] = [
                    ZoneRect(0, 0, 0.2, 0.7, name: "chat"), ZoneRect(0, 0.7, 0.2, 0.3),
                    ZoneRect(0.2, 0, 0.55, 1, name: "editor"), ZoneRect(0.75, 0, 0.25, 0.3, name: "build log"),
                    ZoneRect(0.75, 0.3, 0.25, 0.3), ZoneRect(0.75, 0.6, 0.25, 0.4, name: "notes and references"),
                ]
            }
        }
        model.screenCount = screens.count
        model.screenNames = screens.map(\.name)
        model.screenSizes = screens.map(\.size)
        model.screenDescriptions = screens.map { "\(Int($0.size.width)) × \(Int($0.size.height))" }
        for (index, screen) in screens.enumerated() { model.screenAssignments[index] = screen.set }
    }

    static func png(of view: some View, size: CGSize, dark: Bool, titled: Bool = false) async throws -> Data {
        if environment["PLONK_GLASS"] == "1" {
            return try await LiveWindow.png(of: view, size: size, dark: dark, titled: titled)
        }
        // Never ordered in, so nothing appears on the screen of whoever runs it.
        let window = NSWindow(
            contentRect: CGRect(origin: .zero, size: size), styleMask: [.borderless],
            backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        let host = NSHostingView(rootView: view.environment(\.colorScheme, dark ? .dark : .light))
        window.contentView = host
        host.frame = CGRect(origin: .zero, size: size)
        // Two passes with the run loop between them: preferences and popovers
        // settle after the first.
        for _ in 0..<3 {
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(120))
        }
        let scale = 2
        let bitmap = try #require(
            NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: Int(size.width) * scale, pixelsHigh: Int(size.height) * scale,
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        bitmap.size = size
        let context = try #require(NSGraphicsContext(bitmapImageRep: bitmap))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        (dark ? NSColor(white: 0.35, alpha: 1) : NSColor(white: 0.85, alpha: 1)).setFill()
        CGRect(origin: .zero, size: size).fill()
        NSGraphicsContext.restoreGraphicsState()
        host.cacheDisplay(in: host.bounds, to: bitmap)
        return try #require(bitmap.representation(using: .png, properties: [:]))
    }
}
