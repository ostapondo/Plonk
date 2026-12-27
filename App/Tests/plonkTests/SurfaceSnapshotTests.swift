import AppKit
import SwiftUI
import Testing

@testable import plonk

/// Draws what lives outside the main window into a PNG, the way
/// PageSnapshotTests draws a page, and with the same options:
///
///     PLONK_SNAPSHOT=/tmp/panel.png PLONK_SURFACE=panel ./scripts/test.sh --filter SurfaceSnapshotTests
///
/// `PLONK_SURFACE` is one or more of panel, icons, overlay, palette, zonesets
/// and those in `WindowSurfaces`. `PLONK_STATE` changes the panel: a comma-separated list of awake,
/// held, edge, nowindow, excluded, many, keys. No window is ordered in,
/// except by `PLONK_GLASS=1`.
@MainActor
struct SurfaceSnapshotTests {
    nonisolated private static let environment = PageSnapshotTests.environment

    @Test(.enabled(if: environment["PLONK_SNAPSHOT"] != nil && environment["PLONK_SURFACE"] != nil))
    func draw() async throws {
        let environment = Self.environment
        let path = try #require(environment["PLONK_SNAPSHOT"])
        let dark = environment["PLONK_THEME"] != "light"
        let surfaces = (environment["PLONK_SURFACE"] ?? "").split(separator: ",").map(String.init)
        for surface in surfaces {
            let model = PageSnapshotTests.model(environment)
            let states = Set((environment["PLONK_STATE"] ?? "").split(separator: ",").map(String.init))
            let (view, size) = try #require(Self.surface(surface, model: model, states: states))
            let png = try await PageSnapshotTests.png(of: view, size: size, dark: dark)
            var url = URL(fileURLWithPath: path)
            if surfaces.count > 1 {
                let name = url.deletingPathExtension().lastPathComponent
                url = url.deletingLastPathComponent().appendingPathComponent("\(name)-\(surface).png")
            }
            try png.write(to: url)
        }
    }

    /// None with real glass: there the panel fills its window, as it does in the
    /// app, or a fault at the window's corners would not show.
    private static var margin: CGFloat { environment["PLONK_GLASS"] == "1" ? 0 : 20 }

    private static func surface(_ name: String, model: AppModel, states: Set<String>) -> (AnyView, CGSize)? {
        switch name {
        case "panel":
            let view = panel(model, states)
            return (
                AnyView(view.0.padding(margin)),
                CGSize(width: view.1.width + margin * 2, height: view.1.height + margin * 2)
            )
        case "icons": return (AnyView(IconSheet()), CGSize(width: 400, height: 120))
        case "overlay":
            return (AnyView(OverlaySheet(config: model.config)), CGSize(width: 1440, height: 864))
        case "palette":
            let zones = BuiltinZoneSets.all["Priority"] ?? []
            let commands = [
                PlonkCommand(
                    id: "set", title: String(localized: .paletteUseZoneSet("Priority")),
                    group: String(localized: .paletteGroupZoneSets), keys: ["⌃", "⌥", "⇧", "3"],
                    icon: "rectangle.split.2x1", zones: zones
                ) {}
            ]
            let view = CommandPaletteView(
                commands: commands, agent: "Claude Code", query: "priority", onAsk: { _ in }, onClose: {})
            return (
                AnyView(view.glass(from: model).padding(margin)),
                CGSize(width: 680 + margin * 2, height: 462 + margin * 2)
            )
        case "zonesets":
            let view = ZoneSetPaletteView(model: model, screenIndex: 0) {}
            return (
                AnyView(view.glass(from: model).padding(margin)),
                CGSize(width: 560 + margin * 2, height: 462 + margin * 2)
            )
        default: return WindowSurfaces.surface(name, model: model)
        }
    }

    private static func panel(_ model: AppModel, _ states: Set<String>) -> (some View, CGSize) {
        model.awakeOn = states.contains("awake")
        model.awakeHeld = states.contains("held") || model.awakeOn
        if states.contains("edge") { model.screenAssignments[0] = "" }
        if states.contains("many") {
            for index in 1...14 {
                model.config.workspaces["Desk \(index)"] = Workspace(items: [])
                model.config.zoneSets["Mine \(index)"] = BuiltinZoneSets.all["Thirds"]
            }
        }
        var front = StatusPanelContent.Front.window(app: "Xcode")
        if states.contains("nowindow") { front = .none }
        if states.contains("excluded") { front = .excluded(app: "Steam") }
        let content = StatusPanelContent(model: model, screen: 0, front: front)
        let state = StatusPanelState(content: content, available: 860)
        if states.contains("keys") { state.selection = .tile(.ruler) }
        return (
            StatusPanelView(model: model, state: state) { _ in },
            CGSize(width: StatusPanelLayout.width, height: state.layout.height)
        )
    }
}

/// The icon in every state, on a dark menu bar and on a light one.
private struct IconSheet: View {
    var body: some View {
        VStack(spacing: 0) {
            row(.darkAqua, NSColor(white: 0.09, alpha: 1))
            row(.aqua, NSColor(white: 0.93, alpha: 1))
        }
    }

    private func row(_ name: NSAppearance.Name, _ bar: NSColor) -> some View {
        HStack(spacing: 24) {
            icon(.ready, nil)
            icon(.held, nil)
            icon(.awake, nil)
            icon(.lidClosed, nil)
            icon(.ready, .update)
            icon(.ready, .permission)
            icon(.awake, .permission)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(bar))
        .environment(\.colorScheme, name == .darkAqua ? .dark : .light)
    }

    private func icon(_ cube: StatusIconState.Cube, _ badge: StatusIconState.Badge?) -> some View {
        Image(nsImage: StatusIcon.image(for: cube))
            .foregroundStyle(Ink.text)
            .frame(width: 30, height: 24)
            .overlay { if badge != nil { Badge(badge: badge) } }
    }

    private struct Badge: NSViewRepresentable {
        let badge: StatusIconState.Badge?

        func makeNSView(context: Context) -> NSView {
            let box = NSView(frame: NSRect(x: 0, y: 0, width: 30, height: 24))
            let dot = StatusIconBadge()
            dot.badge = badge
            dot.frame = StatusIconBadge.frame(in: box.bounds)
            box.addSubview(dot)
            return box
        }

        func updateNSView(_ view: NSView, context: Context) {}
    }
}

/// The drag overlay with the pointer over its second zone.
private struct OverlaySheet: NSViewRepresentable {
    let config: Config

    func makeNSView(context: Context) -> NSView {
        let view = ZoneOverlayView(frame: NSRect(x: 0, y: 0, width: 1440, height: 864))
        var appearance = ZoneAppearance(config)
        appearance.gap = 4
        var zones = BuiltinZoneSets.all["Priority"] ?? []
        zones[2].name = "build log"
        view.rebuild(zones: zones, size: view.frame.size, appearance: appearance)
        view.paint(highlighted: [1], appearance: appearance)
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {}
}
