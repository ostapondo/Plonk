import SwiftUI

// Which pages exist and where they sit.
//
// The sidebar lists destinations. One holding a single page is that page; one
// holding several shows them as tabs, in the order they have here. What that
// comes to with some features off is worked out in PageNavigation.

enum SettingsPages {
    static let groups: [SettingsGroup] = [
        SettingsGroup(id: "home", title: .pageHome, icon: "house"),
        SettingsGroup(id: "zones", title: .pageZones, icon: "rectangle.split.2x1"),
        SettingsGroup(id: "workspaces", title: .pageWorkspaces, icon: "rectangle.on.rectangle"),
        SettingsGroup(id: "capture", title: .groupCapture, icon: "dot.viewfinder"),
        SettingsGroup(id: "agents", title: .groupAgents, icon: "server.rack"),
        SettingsGroup(id: "settings", title: .groupSettings, icon: "slider.horizontal.3", atBottom: true),
    ]

    static let all: [SettingsPage] = [
        SettingsPage(id: "home", title: .pageHome, parent: "home") {
            AnyView(HomePage(model: $0))
        },
        SettingsPage(id: "zones", title: .pageZones, parent: "zones") {
            AnyView(ZonesPage(model: $0))
        },
        SettingsPage(id: "workspaces", title: .pageWorkspaces, parent: "workspaces") {
            AnyView(WorkspacesPage(model: $0))
        },
        SettingsPage(id: "shot", title: .pageShot, parent: "capture") {
            AnyView(ShotPage(model: $0))
        },
        SettingsPage(id: "mouse", title: .pageMouse, parent: "capture") {
            AnyView(MousePage(model: $0))
        },
        SettingsPage(id: "ruler", title: .pageRuler, parent: "capture") {
            AnyView(RulerPage(model: $0))
        },
        SettingsPage(id: "ai", title: .pageAI, tab: .tabConnect, parent: "agents") {
            AnyView(AIPage(model: $0))
        },
        SettingsPage(id: "voice", title: .pageVoice, parent: "agents") {
            AnyView(VoicePage(model: $0))
        },
        SettingsPage(id: "features", title: .pageFeatures, tab: .tabGeneral, parent: "settings") {
            AnyView(FeaturesPage(model: $0))
        },
        SettingsPage(id: "appearance", title: .pageAppearance, parent: "settings") {
            AnyView(AppearancePage(model: $0))
        },
        SettingsPage(id: "shortcuts", title: .pageShortcuts, parent: "settings") {
            AnyView(ShortcutsPage(model: $0))
        },
        SettingsPage(id: "awake", title: .pageAwake, parent: "settings") {
            AnyView(AwakePage(model: $0))
        },
        SettingsPage(id: "update", title: .pageUpdate, parent: "settings") {
            AnyView(UpdatePage(model: $0))
        },
    ]
}
