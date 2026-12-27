import Foundation

// The window's own furniture: sidebar, top bar, and the names of the
// destinations and pages. English values live in
// Resources/en.lproj/Localizable.strings.

extension LocalizedStringResource {
    static let appName = Self.key("app.name")
    static let appRunACommand = Self.key("app.runACommand")
    static let appPages = Self.key("app.pages")
    static let appSaved = Self.key("app.saved")
    static let appNeedsAttention = Self.key("app.needsAttention")
    static let appReportBug = Self.key("app.reportBug")
    static let appAllPermissionsGranted = Self.key("app.allPermissionsGranted")
    static let appAccessibility = Self.key("app.accessibility")
    static let appScreenRecording = Self.key("app.screenRecording")

    static func appVersion(_ version: String) -> LocalizedStringResource {
        Self.key("app.version \(version)")
    }

    /// The line the sidebar signs off with: the app, and what is installed.
    static func appNameVersion(_ version: String) -> LocalizedStringResource {
        Self.key("app.nameVersion \(version)")
    }

    static func appOpenWorkspace(_ name: String) -> LocalizedStringResource {
        Self.key("app.openWorkspace \(name)")
    }

    static func appSavedCount(_ count: Int) -> LocalizedStringResource {
        Self.key("app.savedCount \(count)")
    }

    static func appGrantNamed(_ permission: String) -> LocalizedStringResource {
        Self.key("app.grantNamed \(permission)")
    }

    static func appAgentCount(_ count: Int) -> LocalizedStringResource {
        Self.key("app.agentCount \(count)")
    }

    static let groupCapture = Self.key("group.capture")
    static let groupAgents = Self.key("group.agents")
    static let groupSettings = Self.key("group.settings")

    static let tabGeneral = Self.key("tab.general")
    static let tabConnect = Self.key("tab.connect")

    static let pageHome = Self.key("page.home")
    static let pageZones = Self.key("page.zones")
    static let pageWorkspaces = Self.key("page.workspaces")
    static let pageShot = Self.key("page.shot")
    static let pageMouse = Self.key("page.mouse")
    static let pageRuler = Self.key("page.ruler")
    static let pageAI = Self.key("page.ai")
    static let pageVoice = Self.key("page.voice")
    static let pageAppearance = Self.key("page.appearance")
    static let pageShortcuts = Self.key("page.shortcuts")
    static let pageAwake = Self.key("page.awake")
    static let pageUpdate = Self.key("page.update")
    static let pageFeatures = Self.key("page.features")
}
