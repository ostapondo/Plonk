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
/// list of features to switch off; `PLONK_GLASS=1` asks for Liquid Glass.
/// `PLONK_PAGE=a,b` draws several, putting the page's name in the file's.
///
/// What is behind the window is not in the picture: glass and the desktop blur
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
                of: MainWindowView(model: model), size: CGSize(width: size[0], height: size[1]), dark: dark)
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
        model.config = config
        model.settingsGroups = SettingsPages.groups
        model.settingsPages = SettingsPages.all
        model.appVersion = "0.4.4"
        model.screenCount = 2
        model.screenAssignments = [0: "Priority", 1: "Halves"]
        model.screenDescriptions = ["5120 × 2880", "1728 × 1117"]
        model.screenSizes = [CGSize(width: 5120, height: 2880), CGSize(width: 1728, height: 1117)]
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

    static func png(of view: some View, size: CGSize, dark: Bool) async throws -> Data {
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
