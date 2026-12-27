import AppKit
import SwiftUI

// The window the panel under the menu bar icon lives in. It takes the keys but
// never activates Plonk, so the app in front stays in front and the window a
// zone is for is still the one with focus when the panel has gone.

final class StatusPanelController: NSObject {
    private let model: AppModel
    private var window: StatusPanelWindow?
    private var state: StatusPanelState?
    private var monitors: [Any] = []
    private var observers: [NSObjectProtocol] = []
    /// The icon the panel hangs from.
    private var icon = CGRect.zero
    private(set) var screen = 0
    /// When a press right beside the icon last closed the panel.
    private var closedByIconPress = -TimeInterval.infinity

    /// What belongs on the panel, asked for again whenever something changes.
    var content: (_ screen: Int) -> StatusPanelContent = { _ in StatusPanelContent() }
    var onPress: ((StatusPanelItem, _ screen: Int) -> Void)?
    var onClose: (() -> Void)?

    init(model: AppModel) {
        self.model = model
    }

    var isOpen: Bool { window != nil }

    /// Whether the click the icon is reporting is the one that just closed the
    /// panel. On a second display the icon's place is a guess, so its far side
    /// can count as outside; the press closes and the release would reopen.
    var wasJustClosedByIcon: Bool { ProcessInfo.processInfo.systemUptime - closedByIconPress < 0.5 }

    /// False when there is nothing to put on the panel.
    func open(under icon: CGRect, screen: Int) -> Bool {
        close()
        let screens = NSScreen.screens
        guard screens.indices.contains(screen) else { return false }
        let content = content(screen)
        guard !content.isEmpty else { return false }
        self.icon = icon
        self.screen = screen
        let state = StatusPanelState(content: content)
        self.state = state

        let window = StatusPanelWindow(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        window.title = String(localized: .appName)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = .popUpMenu
        window.hasShadow = true
        window.isReleasedWhenClosed = false
        window.hidesOnDeactivate = false
        window.animationBehavior = .none
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .transient, .ignoresCycle]
        window.onKey = { [weak self] in self?.handle($0) }
        let host = NSHostingView(
            rootView: StatusPanelView(model: model, state: state) { [weak self] in self?.press($0) })
        // `place` sizes the window; the view would pull it back to the old size.
        host.sizingOptions = []
        window.contentView = host
        self.window = window
        place()
        window.makeKeyAndOrderFront(nil)
        watch()
        return true
    }

    func close() {
        guard let window else { return }
        self.window = nil
        state = nil
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        observers.forEach {
            NotificationCenter.default.removeObserver($0)
            NSWorkspace.shared.notificationCenter.removeObserver($0)
        }
        observers = []
        window.orderOut(nil)
        window.contentView = nil
        onClose?()
    }

    /// Take up whatever has changed: another set, Awake running out, a
    /// permission granted while the panel was up.
    func refresh() {
        guard let state else { return }
        let content = content(screen)
        guard !content.isEmpty else { return close() }
        guard content != state.content else { return }
        state.content = content
        if let selection = state.selection, !content.rows.contains(where: { $0.contains(selection) }) {
            state.selection = nil
        }
        place()
    }

    private func place() {
        let screens = NSScreen.screens
        guard let window, let state, screens.indices.contains(screen) else { return }
        let visible = screens[screen].visibleFrame
        let layout = StatusPanelLayout(
            state.content, available: StatusPanelPlacement.available(under: icon, visible: visible))
        state.layout = layout
        window.setFrame(
            StatusPanelPlacement.frame(
                size: CGSize(width: StatusPanelLayout.width, height: layout.height),
                under: icon, visible: visible),
            display: true)
        window.invalidateShadow()
    }

    // MARK: - Pressing

    private func press(_ item: StatusPanelItem) {
        let screen = screen
        guard item.closesPanel else {
            onPress?(item, screen)
            return refresh()
        }
        close()
        // Once the panel is gone: a capture would photograph it, and a window
        // that has just been moved should not be fighting this one for focus.
        DispatchQueue.main.async { [weak self] in self?.onPress?(item, screen) }
    }

    private func handle(_ key: StatusPanelKey) {
        guard let state else { return }
        switch key {
        case .close: close()
        case .press: state.selection.map(press)
        case .digit(let number):
            let item = StatusPanelItem.zone(number - 1)
            if state.content.rows.contains(where: { $0.contains(item) }) { press(item) }
        default: state.selection = state.content.item(from: state.selection, moving: key)
        }
    }

    // MARK: - Going away

    /// Anything that means the user has moved on. A press on the icon is left
    /// to the icon, or closing here would have it open the panel straight back.
    private func watch() {
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        let global = NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] _ in
            self?.pressedOutside()
        }
        let local = NSEvent.addLocalMonitorForEvents(matching: clicks) { [weak self] event in
            if let self, event.window !== window { pressedOutside() }
            return event
        }
        monitors = [global, local].compactMap { $0 }

        let workspace = NSWorkspace.shared.notificationCenter
        observers = [
            NSWorkspace.activeSpaceDidChangeNotification, NSWorkspace.didActivateApplicationNotification,
        ].map { name in
            workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.close() }
        }
        observers.append(
            NotificationCenter.default.addObserver(
                forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
            ) { [weak self] _ in self?.close() })
        // Another panel took the keys: Spotlight, or one of Plonk's own.
        observers.append(
            NotificationCenter.default.addObserver(
                forName: NSWindow.didResignKeyNotification, object: window, queue: .main
            ) { [weak self] _ in
                // With no button down it was not the icon that took them.
                if NSEvent.pressedMouseButtons == 0 { self?.close() } else { self?.pressedOutside() }
            })
    }

    private func pressedOutside() {
        let pointer = NSEvent.mouseLocation
        guard isOpen, !StatusPanelPlacement.isOnIcon(pointer, icon: icon) else { return }
        if StatusPanelPlacement.isBesideIcon(pointer, icon: icon) {
            closedByIconPress = ProcessInfo.processInfo.systemUptime
        }
        close()
    }
}

/// Takes the keys without taking the app forward with it.
private final class StatusPanelWindow: NSPanel {
    var onKey: ((StatusPanelKey) -> Void)?

    override var canBecomeKey: Bool { true }

    /// Ahead of the views: a button that has focus would keep Return and the
    /// arrows for itself.
    override func sendEvent(_ event: NSEvent) {
        let held = event.type == .keyDown ? event.modifierFlags.intersection([.command, .control, .option]) : []
        if event.type == .keyDown, held.isEmpty,
            let key = StatusPanelKey(
                code: Int(event.keyCode), characters: event.charactersIgnoringModifiers,
                shift: event.modifierFlags.contains(.shift))
        {
            onKey?(key)
            return
        }
        super.sendEvent(event)
    }
}
