import AppKit
import ApplicationServices

// Wiring for the menu bar item: the panel a left click opens, the menu a right
// click does, and what each thing on them asks the app for. One module, one
// file beside AppDelegate; see AGENTS.md.

extension AppDelegate {
    func setupStatusMenu() {
        statusMenu = StatusMenuController()
        statusMenu.onOpenPanel = { [weak self] button, pointer in
            self?.toggleStatusPanel(button: button, pointer: pointer)
        }
        statusMenu.onOpenMenu = { [weak self] in self?.statusPanel.close() }
        statusMenu.onOpenWindow = { [weak self] in self?.openMainWindow() }
        statusMenu.onOpenSettings = { [weak self] in self?.openPage("features") }
        statusMenu.agentEntries = { [weak self] in
            guard let self else { return [] }
            var names = agents.onlineNames()
            for adapter in store.config.agentAdapters where !names.contains(adapter.name) {
                names.append(adapter.name)
            }
            if let selected = store.config.selectedAgent, !names.contains(selected) {
                names.append(selected)
            }
            return names.map { ($0, $0 == self.store.config.selectedAgent) }
        }
        statusMenu.isExclusive = { [weak self] in self?.store.config.agentExclusive ?? false }
        statusMenu.onSelectAgent = { [weak self] name in self?.update(\.selectedAgent, to: name) }
        statusMenu.onToggleExclusive = { [weak self] in
            guard let self else { return }
            update(\.agentExclusive, to: !store.config.agentExclusive)
        }
        setupStatusPanel()
        refreshStatusMenu()
    }

    private func setupStatusPanel() {
        statusPanel.content = { [weak self] screen in
            guard let self else { return StatusPanelContent() }
            // Accessibility granted while the panel is up: now it can be known.
            if panelTarget.isUnresolved, windows.isTrusted { panelTarget = currentPanelTarget() }
            return StatusPanelContent(model: model, screen: screen, front: panelTarget.front)
        }
        statusPanel.onPress = { [weak self] item, screen in self?.run(item, onScreen: screen) }
        statusPanel.onClose = { [weak self] in self?.statusMenu.setPressed(false) }
    }

    private func toggleStatusPanel(button: CGRect?, pointer: CGPoint?) {
        guard !statusPanel.isOpen else { return statusPanel.close() }
        guard !statusPanel.wasJustClosedByIcon else { return }
        // Asked before the panel is up, while the answer is still the window
        // the user was in.
        panelTarget = currentPanelTarget()
        refreshPermissions()
        let icon = StatusPanelPlacement.icon(
            button: button, pointer: pointer, screens: NSScreen.screens.map(\.frame))
        if let icon, statusPanel.open(under: icon.frame, screen: icon.screen) {
            statusMenu.setPressed(true)
        } else {
            statusMenu.showMenu()
        }
    }

    private func currentPanelTarget() -> PanelTarget {
        guard let app = frontApp.current else { return PanelTarget() }
        let name = app.localizedName ?? String(localized: .guideThisApp)
        guard !isExcluded(app) else { return PanelTarget(front: .excluded(app: name)) }
        // Without the permission nobody can say whether it has a window. The
        // panel asks for the permission, and keeps the zones out of reach.
        guard windows.isTrusted else { return PanelTarget(front: .window(app: name)) }
        guard let window = windows.focusedWindow(of: app) else { return PanelTarget() }
        return PanelTarget(front: .window(app: name), app: app, window: window)
    }

    /// Each of these is what a shortcut, the palette or the window already does.
    private func run(_ item: StatusPanelItem, onScreen screen: Int) {
        switch item {
        case .grant(.accessibility): PrivacySettings.openAccessibility()
        case .grant(.screenRecording): PrivacySettings.openScreenRecording()
        case .zone(let index): send(panelTarget, toZone: index, onScreen: screen)
        case .zoneSet(let name): assignZoneSet(name, toScreen: screen)
        case .workspace(let name): launchWorkspace(named: name, onScreen: nil)
        case .tile(.awake): awake.toggle()
        case .tile(let tile): tile.action.map(perform)
        }
    }

    /// The same move as clicking a zone while ⌃⌥Z is held: placed by
    /// WindowManager, and remembered so ⌃⌥0 can put it back.
    private func send(_ target: PanelTarget, toZone index: Int, onScreen screen: Int) {
        let zones = zones(onScreen: screen)
        guard let app = target.app, let window = target.window, zones.indices.contains(index) else { return }
        // Closed while the panel was up.
        guard let before = windows.frame(ofWindow: window) else {
            HUD.shared.show(.menuNoWindow)
            return
        }
        windows.apply(
            frac: zones[index].frac, toWindow: window, screenIndex: screen, gap: zoneGapPoints(onScreen: screen))
        dragSnap.onSnap?(window, before, zones[index].frac, screen)
        // Behind one of Plonk's windows, the move would not be seen.
        if NSWorkspace.shared.frontmostApplication != app { windows.focus(window, of: app) }
    }

    /// The icon, and the panel if it is up.
    func refreshStatusMenu() {
        let state = StatusIconState(
            awake: awake.isOn, wanted: awake.wants, lidClosed: lidSleep.isArmed,
            updateReady: updates.available != nil,
            permissionMissing: !StatusPanelContent.missing(
                accessibility: model.accessibilityGranted, screenRecording: model.screenRecordingGranted,
                in: store.config
            ).isEmpty)
        let status = lidSleep.isArmed ? LocalizedStringResource.awakeStatusLidClosed : awake.statusText
        var tooltip = String(localized: .menuTooltip(String(localized: status)))
        switch state.badge {
        case .permission: tooltip += "\n" + String(localized: .appNeedsAttention)
        case .update: tooltip += "\n" + String(localized: .menuUpdateTo(updates.available?.version.text ?? ""))
        case nil: break
        }
        statusMenu.refresh(state, tooltip: tooltip)
        statusPanel.refresh()
    }
}

/// The window the panel's zones are for, taken down before the panel opens.
struct PanelTarget {
    var front = StatusPanelContent.Front.none
    var app: NSRunningApplication?
    var window: AXUIElement?

    /// An app is in front, but without the permission its window was not asked for.
    var isUnresolved: Bool {
        if case .window = front { return window == nil }
        return false
    }
}
