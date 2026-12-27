import AppKit

// The shell around the modules: how the app looks, how a command is run, and
// what happens when someone opens an app that is already running.
//
// None of it is a module in the sense AGENTS.md means, so none of it gets an
// HTTP route or an MCP tool. An agent that wants to change the theme is asking
// the wrong question.

extension AppDelegate {
    /// Opening an app that is already running means "show me your window" —
    /// that is what a Dock click does, and what double-clicking the bundle in
    /// Finder should do. Without this, a menu bar app looks broken: it is
    /// running, and nothing happens.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openMainWindow()
        return true
    }

    func openMainWindow() {
        refreshPermissions()
        presenter.showMainWindow()
    }

    func applyAppearance() {
        store.config.appearance.apply(to: NSApp)
        GlassSupport.userEnabled = store.config.appearance.liquidGlass
    }

    /// A spoken command, run through the same calls the hotkeys use — so a
    /// sentence cannot reach anything a key could not.
    func run(_ command: VoiceCommand) {
        switch command {
        case .preset(let preset): commands.apply(preset)
        case .zone(let number): commands.snap(toZone: number)
        case .namedZone(let number, _): commands.snap(toZone: number)
        case .putBack: commands.unsnap()
        case .focus(let direction): commands.moveFocus(direction)
        case .throwToDisplay(let next): commands.throwToDisplay(next: next)
        case .resize(let larger): commands.resize(larger: larger)
        case .cycleZone: commands.cycleZone(backwards: false)
        case .showZones: dragSnap.previewZones()
        case .awake(let minutes):
            update(\.awakeTimeoutMinutes, to: minutes ?? 0)
            setAwake(true)
        case .awakeOff: setAwake(false)
        case .capture(let mode): capture(mode)
        case .launchWorkspace(let name): launchWorkspace(named: name, onScreen: nil)
        }
    }

    func openCommandPalette() {
        // The same key closes it. Reopening instead would rebuild the window
        // with an empty field, throwing away a half-typed sentence for anyone
        // who pressed it twice wondering whether it had registered.
        if presenter.isCommandPaletteOpen {
            presenter.closeCommandPalette()
            return
        }
        presenter.showCommandPalette(
            commands: paletteCommands(),
            agent: store.config.selectedAgent
        ) { [weak self] prompt in
            self?.askAgent(prompt)
        }
    }

    /// Runs a CLI adapter for a prompt, and says on screen how it went.
    ///
    /// The process can take the better part of a minute, so "it started" and
    /// "it worked" are different pieces of news and both have to be delivered.
    /// Before this only the first one was, for two seconds, and a failure was
    /// an NSLog nobody reads — which from the palette looked exactly like a
    /// window closing and nothing happening.
    func launchAdapter(_ adapter: AgentAdapter, prompt: String) {
        let started = Date()
        var ticks = 0
        var progress: Timer?
        let beat = {
            ticks += 1
            let dots = String(repeating: "·", count: 1 + ticks % 3)
            let seconds = Int(Date().timeIntervalSince(started).rounded())
            // Longer than the interval, so the panel never blinks out between
            // beats, and short enough to clear itself if this stops ticking.
            HUD.shared.show(.hudWorking(adapter.name, dots, seconds), duration: 3)
        }
        let stopProgress = {
            progress?.invalidate()
            progress = nil
        }
        beat()
        progress = Timer.scheduledTimer(withTimeInterval: 0.6, repeats: true) { _ in beat() }
        adapterRunner.run(adapter, prompt: prompt) { result in
            stopProgress()
            switch result {
            case .finished(let finished) where finished.status == 0:
                HUD.shared.show(.hudFinished(adapter.name, finished.seconds))
            case .finished(let finished):
                let failure = String(localized: .hudFailed(adapter.name, Int(finished.status)))
                let detail = finished.lastError.isEmpty ? "" : ": \(finished.lastError.prefix(70))"
                HUD.shared.show(failure + detail)
            case .couldNotStart(let message):
                HUD.shared.show(.hudWouldNotStart(adapter.name, message))
            }
        }
    }

    /// Whatever was typed into the palette that was not a command. It takes the
    /// same call the voice path makes, so a sentence typed and a sentence spoken
    /// reach the agent by one road and fail in one way.
    func askAgent(_ prompt: String) {
        let text = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let response = router.dispatch(prompt: text)
        let agent = (response.json["agent"] as? String) ?? String(localized: .paletteTheAgent)
        if response.json["error"] != nil {
            // Router answers an API caller, and tells it to pass an "agent"
            // field. There is no field here — there is a menu.
            HUD.shared.show(
                store.config.selectedAgent == nil
                    ? String(localized: .hudNoActiveAgent)
                    : (response.json["error"] as? String ?? String(localized: .hudWentNowhere)))
        } else if response.json["note"] != nil {
            // Queued for a session that has never connected. Saying "→ agent"
            // here would be the silent success this was meant to stop.
            HUD.shared.show(.hudWaitingFor(agent))
        } else {
            HUD.shared.show(.hudSentTo(agent, text))
        }
    }

    /// Every shortcut acts on whatever window is in front, and while the palette
    /// is up that is Plonk's own. Hiding first hands the front back to the app
    /// the user was actually looking at; the delay is for macOS to finish the
    /// switch, because the accessibility API answers with the old front window
    /// for a beat after `hide` returns.
    private func runOnTheFrontWindow(_ body: @escaping () -> Void) {
        NSApp.hide(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: body)
    }

    /// Everything ⌘K can run, grouped the way the palette shows it.
    ///
    /// Built from the same lists the rest of the app uses — the hotkey actions,
    /// the saved workspaces, the zone sets, the settings pages — so a command
    /// cannot fall out of step with what the app can actually do.
    func paletteCommands() -> [PlonkCommand] {
        var result: [PlonkCommand] = []

        // Every action but the one that opened this. Running it would hide the
        // window to reach the front app and then reopen the palette on top of
        // nothing, which is a loop with a side effect.
        for action in HotkeyAction.allCases
        where action != .commandPalette && store.config.activeHotkeys[action] != nil {
            result.append(
                PlonkCommand(
                    id: "hotkey.\(action.rawValue)",
                    title: String(localized: action.title),
                    group: String(localized: action.group.title),
                    keys: model.hotkeyParts[action.rawValue] ?? [], icon: action.symbol
                ) { [weak self] in
                    self?.runOnTheFrontWindow { self?.perform(action) }
                })
        }

        for name in model.workspaceNames where store.config.isEnabled(.workspaces) {
            result.append(
                PlonkCommand(
                    id: "workspace.\(name)",
                    title: String(localized: .paletteLaunchWorkspace(name)),
                    group: String(localized: .paletteGroupWorkspaces),
                    icon: "rectangle.on.rectangle"
                ) { [weak self] in
                    self?.launchWorkspace(named: name, onScreen: nil)
                })
        }

        for (index, name) in model.zoneSetNames.enumerated() where store.config.isEnabled(.zones) {
            // The main screen, said out loud: the palette has no cursor to read
            // a screen from the way the shortcut does.
            let title = model.displayName(forZoneSet: name)
            // The shortcut swaps the screen under the pointer, so it is only
            // this command's when there is no other screen to swap.
            let key = model.screenCount == 1 ? model.hotkeyParts["layout\(index + 1)"] : nil
            result.append(
                PlonkCommand(
                    id: "zoneset.\(name)",
                    title: String(localized: .paletteUseZoneSet(title)),
                    group: String(localized: .paletteGroupZoneSets), keys: key ?? [],
                    icon: "rectangle.split.2x1", zones: model.zoneSets[name] ?? []
                ) { [weak self] in
                    self?.assignZoneSet(name, toScreen: 0)
                })
        }

        if store.config.isEnabled(.zones) {
            result.append(
                PlonkCommand(
                    id: "app.zoneSetPalette",
                    title: String(localized: .palettePickZoneSet),
                    group: String(localized: .paletteGroupZoneSets), icon: "rectangle.3.group"
                ) { [weak self] in
                    self?.openZoneSetPalette()
                })
            result.append(
                PlonkCommand(
                    id: "app.editZones", title: String(localized: .paletteEditZoneSets),
                    group: String(localized: .paletteGroupZoneSets), icon: "pencil"
                ) { [weak self] in
                    self?.openZonePicker()
                })
        }
        if store.config.isEnabled(.awake) {
            result.append(
                PlonkCommand(
                    id: "app.awake",
                    title: awake.wants
                        ? String(localized: .paletteStopAwake)
                        : String(localized: .paletteKeepAwake),
                    group: String(localized: .paletteGroupGadgets), icon: Feature.awake.icon
                ) { [weak self] in
                    guard let self else { return }
                    setAwake(!awake.wants)
                })
        }
        result.append(
            PlonkCommand(
                id: "app.update", title: String(localized: .paletteCheckUpdates),
                group: String(localized: .paletteGroupGadgets), icon: "arrow.down.circle"
            ) { [weak self] in
                self?.checkForUpdates()
            })

        for page in model.visiblePages {
            result.append(
                PlonkCommand(
                    id: "page.\(page.id)",
                    title: String(
                        localized:
                            .paletteOpenPage(String(localized: page.title))),
                    group: String(localized: .paletteGroupSettings),
                    icon: SettingsPages.groups.first { $0.id == page.parent }?.icon ?? "command"
                ) { [weak self] in
                    self?.openPage(page.id)
                })
        }

        return result
    }
}
