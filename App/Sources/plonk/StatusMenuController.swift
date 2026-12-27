import AppKit

// The menu bar item. A left click asks for the panel, which has what is worth
// doing without opening the app. A right click, or a control-click, opens this
// short menu: the app itself, and who may drive it.

final class StatusMenuController: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()
    private let badge = StatusIconBadge()
    private var shown: StatusIconState?

    /// Connected agents plus whether each one is the user's pick, queried when
    /// the menu opens so it always reflects live presence.
    var agentEntries: () -> [(name: String, selected: Bool)] = { [] }
    var isExclusive: () -> Bool = { false }
    /// The version on offer, or nil when the copy is current. Queried when the
    /// menu opens, so a check that lands while it is shut still shows up.
    var updateVersion: () -> String? = { nil }

    /// A left click, with where the button is and where the pointer was; nil
    /// for the pointer when it came from the keyboard or VoiceOver.
    var onOpenPanel: ((_ button: CGRect?, _ pointer: CGPoint?) -> Void)?
    /// The menu is about to open.
    var onOpenMenu: (() -> Void)?
    var onOpenWindow: (() -> Void)?
    var onOpenSettings: (() -> Void)?
    var onSelectAgent: ((String?) -> Void)?
    var onToggleExclusive: (() -> Void)?
    var onOpenUpdate: (() -> Void)?

    override init() {
        super.init()
        guard let button = item.button else { return }
        button.target = self
        button.action = #selector(clicked)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        button.imagePosition = .imageOnly
        button.addSubview(badge)
        button.setAccessibilityLabel(String(localized: .appName))
        // VoiceOver has no right click to offer here.
        button.setAccessibilityCustomActions([
            NSAccessibilityCustomAction(name: String(localized: .menuShow)) { [weak self] in
                // Not from inside the request: the menu runs until it closes,
                // and VoiceOver would be waiting for an answer all that time.
                DispatchQueue.main.async { self?.showMenu() }
                return true
            }
        ])
    }

    func refresh(_ state: StatusIconState, tooltip: String) {
        guard let button = item.button else { return }
        button.toolTip = tooltip
        button.setAccessibilityValue(tooltip)
        guard state != shown else { return }
        shown = state
        button.image = StatusIcon.image(for: state.cube)
        badge.badge = state.badge
        badge.frame = StatusIconBadge.frame(in: button.bounds)
        badge.autoresizingMask = [.minXMargin, .maxXMargin, .minYMargin, .maxYMargin]
    }

    /// Drawn pressed for as long as the panel is up, the way a menu is.
    func setPressed(_ pressed: Bool) {
        // After the click has been dealt with, which ends by unpressing it.
        DispatchQueue.main.async { [weak self] in
            // The menu has taken over and keeps the icon pressed itself.
            guard let self, pressed || item.menu == nil else { return }
            item.button?.highlight(pressed)
        }
    }

    /// Which button was pressed decides what opens.
    static func opensMenu(_ type: NSEvent.EventType?, control: Bool) -> Bool {
        type == .rightMouseUp || type == .rightMouseDown || (control && type == .leftMouseUp)
    }

    @objc private func clicked() {
        // A press by keyboard or VoiceOver has no event of its own, and the
        // last click made anywhere is still the current one.
        let now = ProcessInfo.processInfo.systemUptime
        let event = NSApp.currentEvent.flatMap { now - $0.timestamp < 2 ? $0 : nil }
        if Self.opensMenu(event?.type, control: event?.modifierFlags.contains(.control) == true) {
            showMenu()
            return
        }
        let button = item.button.flatMap { button in
            button.window?.convertToScreen(button.convert(button.bounds, to: nil))
        }
        onOpenPanel?(button, event?.type == .leftMouseUp ? NSEvent.mouseLocation : nil)
    }

    /// The item only has a menu while it is open: with one set, a left click
    /// would open it too.
    func showMenu() {
        onOpenMenu?()
        rebuild(menu)
        item.menu = menu
        item.button?.performClick(nil)
        item.menu = nil
    }

    // MARK: - The menu

    func rebuild(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(entry(.menuOpenPlonk, #selector(openWindow)))
        menu.addItem(entry(.groupSettings, #selector(openSettings), key: ","))
        menu.addItem(agents())
        menu.addItem(.separator())
        // There only while something can be installed.
        if let version = updateVersion() {
            menu.addItem(entry(.menuUpdateTo(version), #selector(openUpdate)))
        }
        // Through a selector of its own rather than NSApplication.terminate:
        // macOS draws an icon beside the standard one, and the whole section
        // indents to make room for it.
        menu.addItem(entry(.menuQuit, #selector(quit), key: "q"))
    }

    private func entry(_ title: LocalizedStringResource, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: String(localized: title), action: action, keyEquivalent: key)
        if !key.isEmpty { item.keyEquivalentModifierMask = .command }
        item.target = self
        return item
    }

    /// Who may drive Plonk. The one picked is named beside the entry.
    private func agents() -> NSMenuItem {
        let item = NSMenuItem(title: String(localized: .aiActiveAgent), action: nil, keyEquivalent: "")
        let submenu = NSMenu()
        item.submenu = submenu
        let entries = agentEntries()
        let selected = entries.first(where: \.selected)?.name
        item.badge = NSMenuItemBadge(string: selected ?? String(localized: .aiAnyAgent))
        guard !entries.isEmpty else {
            submenu.addItem(
                NSMenuItem(title: String(localized: .menuNoAgents), action: nil, keyEquivalent: ""))
            return item
        }

        let any = entry(.aiAnyAgent, #selector(selectAgent(_:)))
        any.state = selected == nil ? .on : .off
        submenu.addItem(any)
        for (name, selected) in entries {
            let entry = NSMenuItem(title: name, action: #selector(selectAgent(_:)), keyEquivalent: "")
            entry.target = self
            entry.representedObject = name
            entry.state = selected ? .on : .off
            submenu.addItem(entry)
        }

        submenu.addItem(.separator())
        let exclusive = entry(.aiExclusive, #selector(toggleExclusive))
        if selected == nil { exclusive.action = nil }
        exclusive.state = isExclusive() ? .on : .off
        submenu.addItem(exclusive)
        return item
    }

    @objc private func openWindow() { onOpenWindow?() }
    @objc private func openSettings() { onOpenSettings?() }
    @objc private func openUpdate() { onOpenUpdate?() }
    @objc private func quit() { NSApp.terminate(nil) }
    @objc private func selectAgent(_ sender: NSMenuItem) { onSelectAgent?(sender.representedObject as? String) }
    @objc private func toggleExclusive() { onToggleExclusive?() }
}
