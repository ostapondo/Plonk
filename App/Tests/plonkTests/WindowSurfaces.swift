import AppKit
import SwiftUI

@testable import plonk

/// More names for `PLONK_SURFACE`: setmanager, editor, guide, hud,
/// hudpicture, and zonekeys for the shortcuts of Zones with every run opened.
@MainActor
enum WindowSurfaces {
    static func surface(_ name: String, model: AppModel) -> (AnyView, CGSize)? {
        switch name {
        case "setmanager":
            model.config.zoneSets["Writing"] = BuiltinZoneSets.all["Thirds"]
            return (AnyView(ZonePickerView(model: model)), CGSize(width: 780, height: 700))
        case "editor":
            let view = FullscreenZoneEditorView(
                model: model, setName: "Priority", seed: nil, screenIndex: 0, done: {})
            return (AnyView(view.background(Color(white: 0.4))), CGSize(width: 1440, height: 864))
        case "guide":
            let view = ShortcutGuideView(appName: "TextEdit", items: guideItems)
            return (AnyView(view), CGSize(width: 720, height: 460))
        case "hud":
            return (
                floating(HUDView(text: String(localized: .hudSaved), image: nil).glass(from: model), 300, 100),
                CGSize(width: 300, height: 100)
            )
        case "hudpicture":
            let picture = NSImage(size: CGSize(width: 520, height: 300), flipped: false) {
                NSColor(Ink.zone(2)).setFill()
                $0.fill()
                return true
            }
            return (
                floating(HUDView(text: String(localized: .hudSaved), image: picture).glass(from: model), 360, 280),
                CGSize(width: 360, height: 280)
            )
        case "zonekeys":
            let view = ZonesShortcuts(model: model, expanded: true).padding(24).frame(
                width: 820, height: 1360, alignment: .top)
            return (AnyView(view.foregroundStyle(Ink.text).background(Ink.page)), CGSize(width: 820, height: 1360))
        default: return nil
        }
    }

    private static func floating(_ view: some View, _ width: CGFloat, _ height: CGFloat) -> AnyView {
        AnyView(view.frame(width: width, height: height).background(Color(white: 0.4)))
    }

    private static let guideItems =
        [
            ("File", "New", "⌘N"), ("File", "Open…", "⌘O"), ("File", "Close", "⌘W"), ("Edit", "Undo", "⌘Z"),
            ("Edit", "Paste and Match Style", "⌥⇧⌘V"), ("Window", "Minimize", "⌘M"),
        ]
        .map { ShortcutGuide.Item(menu: $0.0, title: $0.1, keys: $0.2) }
}
