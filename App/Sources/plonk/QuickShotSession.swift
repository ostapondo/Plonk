import AppKit

@MainActor
final class QuickShotSession: NSObject {
    private let previousApp: NSRunningApplication?
    let model: AppModel
    private let lastRegion: ShotRegionRecord?
    let annotation: ShotAnnotationState
    let delivery: QuickShotDelivery
    private(set) var onClose: (() -> Void)?
    var windows: [QuickShotWindow] = []
    private var inputMonitor: Any?
    var windowTargets = ShotWindowTargets(frontToBack: [])
    var windowSelection = ShotWindowSelection()
    var windowCapture: ShotWindowCaptureBatch?
    let selectionMode: QuickShotSelectionMode
    var extending = false
    lazy var magnifier = QuickShotMagnifierTracker(windows: { [weak self] in self?.windows ?? [] },
                                                   isWaiting: { [weak self] in self?.canSample ?? false })
    var scrolling: ScrollShotSession?
    private var captureTask: Task<Void, Never>?

    init(mode: CaptureMode = .region, previousApp: NSRunningApplication?, model: AppModel, lastRegion: ShotRegionRecord?,
         rememberRegion: @escaping (ShotRegionRecord) -> Void, folder: @escaping () -> String,
         onClose: @escaping () -> Void,
         onEditor: @escaping (ShotCrop, ShotAnnotationState) -> Void,
         onRecognize: @escaping (NSImage) -> Void = { _ in },
         onFinish: @escaping (Bool, String?) -> Void, onImage: ((NSImage?) -> Void)? = nil,
         pinMode: ShotPinMode? = nil, onPin: QuickShotDelivery.Pin? = nil) {
        selectionMode = QuickShotSelectionMode(mode: mode, afterCapture: model.config.shotAfterCapture,
                                               returnsImage: onImage != nil)
        self.previousApp = previousApp
        self.model = model
        self.lastRegion = lastRegion
        annotation = ShotAnnotationState(defaults: model.config.shotAnnotationStyles)
        delivery = QuickShotDelivery(folder: folder, annotation: annotation, rememberRegion: rememberRegion,
                                     onEditor: onEditor, onRecognize: onRecognize, onFinish: onFinish,
                                     afterCapture: model.config.shotAfterCapture, onImage: onImage,
                                     pinMode: pinMode, onPin: onPin)
        self.onClose = onClose
        super.init()
        delivery.close = { [weak self] in self?.close(restoreFocus: $0) }
        delivery.isOpen = { [weak self] in self?.onClose != nil }
    }

    func begin() {
        let screens: [NSScreen]
        if selectionMode == .screen {
            guard let screen = ScreenIdentity.screen(at: NSEvent.mouseLocation) else { return captureFailed() }
            screens = [screen]
        } else {
            screens = NSScreen.screens
            guard !screens.isEmpty else { return captureFailed() }
            windowTargets = ShotWindowTargets(windows: WindowServer.screenshotWindows())
        }
        NotificationCenter.default.addObserver(
            self, selector: #selector(cancel), name: NSApplication.didChangeScreenParametersNotification, object: NSApp
        )
        watchForAppSwitch()
        captureTask = Task { [weak self] in
            do {
                let bitmaps = try await ShotDisplayCapture.capture(screens)
                try Task.checkCancellation()
                guard let self, onClose != nil else { return }
                guard !hasSwitchedApps else { return cancelOnAppSwitch() }
                for (screen, bitmap) in zip(screens, bitmaps) {
                    addWindow(for: screen, bitmap: bitmap)
                }
                if selectionMode == .screen, let window = windows.first { selectEntireDisplay(in: window) }
                present()
            } catch {
                guard let self, onClose != nil else { return }
                captureFailed()
            }
        }
    }

    private func watchForAppSwitch() {
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(frontmostAppChanged), name: NSWorkspace.didActivateApplicationNotification,
            object: nil
        )
    }

    @discardableResult
    func addWindow(for screen: NSScreen, bitmap: ShotBitmap, previewFrame: CGRect? = nil) -> QuickShotWindow {
        let allowsScrolling = previewFrame == nil && selectionMode.keepsRegion && !delivery.completesOnSelect
        let window = QuickShotWindow(frame: screen.frame, visibleFrame: screen.visibleFrame, bitmap: bitmap,
                                     previewFrame: previewFrame, model: model, annotation: annotation,
                                     regionDisplay: .init(screen: screen, bitmap: bitmap), lastRegion: lastRegion,
                                     selectionMode: selectionMode, allowsColorCopy: delivery.allowsColorCopy,
                                     pinMode: previewFrame == nil ? delivery.pinMode : nil,
                                     pinDisplayID: ScreenIdentity.displayID(for: screen),
                                     allowsScrolling: allowsScrolling)
        window.isPinPending = { [weak delivery] in delivery?.isPinPending == true }
        window.canvas.onCancel = { [weak self] in self?.cancel() }
        window.canvas.onOutput = { [weak self, weak window] action, crop in
            guard let self, let window, onClose != nil else { return }
            delivery.perform(action, crop: crop, in: window)
        }
        windows.append(window)
        if previewFrame == nil {
            if selectionMode != .screen { configureTargets(in: window, on: screen) }
            if selectionMode.allowsRegion { configureRegionSelection(in: window) }
        }
        if allowsScrolling {
            window.canvas.onScroll = { [weak self, weak window] in
                if let window, let id = ScreenIdentity.displayID(for: screen) {
                    self?.beginScrolling(in: window, displayID: id)
                } else {
                    HUD.shared.show(.shotScrollFailed)
                }
            }
        }
        return window
    }

    private func configureRegionSelection(in window: QuickShotWindow) {
        window.onRegionPointerChange = { [weak self] point in self?.updatePointer(at: point) }
        window.canvas.onSelect = { [weak self, weak window] in
            if let window { self?.selectionReady(in: window) }
        }
        window.canvas.onDragStateChange = { [weak self] in self?.updateSelectionHints() }
        window.canvas.onSelectDisplay = { [weak self, weak window] byClick in
            // A selection that finishes the capture at once should not follow from a stray click.
            guard let self, let window, !(byClick && delivery.completesOnSelect) else { return }
            selectEntireDisplay(in: window)
        }
        window.canvas.marksAnywhere = { [weak self] in
            self?.windows.contains { $0.canvas.hasMarks } ?? false
        }
    }

    private func selectionReady(in window: QuickShotWindow) {
        guard onClose != nil else { return }
        if delivery.completesOnSelect {
            return delivery.completeSelection(window.canvas.selectedCrop, on: window.regionDisplay)
        }
        windows.filter { $0 !== window }.forEach { $0.canvas.clearSelection() }
        updateSelectionHints()
    }

    func selectEntireDisplay(in window: QuickShotWindow) {
        guard !window.canvas.fixed, selectionMode.allowsRegion, windows.contains(where: { $0 === window }),
              !windows.contains(where: \.canvas.hasMarks) else { return }
        window.canvas.select()
        guard onClose != nil else { return }
        if window.isVisible { window.focusCanvas() }
        windows.filter { $0 !== window }.forEach(dismiss)
        windows = [window]
    }

    func present() {
        guard onClose != nil else { return }
        if inputMonitor == nil { monitorInput() }
        extending = selectionMode.allowsWindows && isWaitingForSelection && NSEvent.modifierFlags.contains(.shift)
        updateSelectionHints()
        for window in windows {
            NotificationCenter.default.addObserver(
                self, selector: #selector(windowResignedKey), name: NSWindow.didResignKeyNotification, object: window
            )
            window.show()
        }
        (windowUnderPointer ?? windows.first)?.focusCanvas()
    }

    private func monitorInput() {
        NotificationCenter.default.addObserver(
            self, selector: #selector(cancelOnAppSwitch), name: NSApplication.didResignActiveNotification,
            object: NSApp
        )
        inputMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.keyDown, .flagsChanged, .mouseMoved, .mouseEntered, .mouseExited,
                       .leftMouseDown, .leftMouseDragged, .leftMouseUp]
        ) { [weak self] event in
            guard let self else { return event }
            if scrolling != nil, event.type != .keyDown { return event }
            switch event.type {
            case .keyDown: return handleShortcut(event) ? nil : event
            case .flagsChanged: shiftChanged(held: event.modifierFlags.contains(.shift))
            case .mouseMoved, .mouseEntered, .mouseExited:
                updatePointer(at: event.type == .mouseMoved
                    ? event.window?.convertPoint(toScreen: event.locationInWindow) ?? NSEvent.mouseLocation
                    : NSEvent.mouseLocation)
            default:
                if windowCapture != nil { return nil }
                if event.type == .leftMouseDown { updatePointer(at: NSEvent.mouseLocation) }
            }
            return event
        }
    }

    var windowUnderPointer: QuickShotWindow? {
        let pointer = NSEvent.mouseLocation
        return windows.first { NSMouseInRect(pointer, $0.frame, false) }
    }

    @objc private func windowResignedKey() {
        // Another display's panel or the Save As sheet can take focus during this event.
        DispatchQueue.main.async { [weak self] in
            guard let self, onClose != nil,
                  !windows.contains(where: { $0.isKeyWindow || $0.attachedSheet?.isKeyWindow == true })
            else { return }
            cancel()
        }
    }

    private func captureFailed() {
        cancel()
        HUD.shared.show(.shotCaptureFailed)
    }

    @objc private func cancel() { close(restoreFocus: true) }

    private var hasSwitchedApps: Bool {
        guard let frontmost = NSWorkspace.shared.frontmostApplication, let previousApp else { return false }
        let pid = frontmost.processIdentifier
        return pid != previousApp.processIdentifier && pid != ProcessInfo.processInfo.processIdentifier
    }
    @objc private func frontmostAppChanged() {
        if hasSwitchedApps { cancelOnAppSwitch() }
    }

    @objc private func cancelOnAppSwitch() { close(restoreFocus: false) }

    func dismiss(_ window: QuickShotWindow) {
        if let sheet = window.attachedSheet { window.endSheet(sheet, returnCode: .cancel) }
        window.canvas.controls.toolbar.dismissTooltip()
        window.orderOut(nil)
    }

    func close(restoreFocus: Bool) {
        guard let onClose else { return }
        let shouldRestore = restoreFocus && NSApp.isActive
        self.onClose = nil
        scrolling?.close()
        scrolling = nil
        captureTask?.cancel()
        captureTask = nil
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        if let inputMonitor { NSEvent.removeMonitor(inputMonitor) }
        inputMonitor = nil
        windowCapture?.cancel()
        windowCapture = nil
        magnifier.stop()
        if restoreFocus, windows.contains(where: \.isVisible) { NSCursor.arrow.set() }
        windows.forEach(dismiss)
        windows.removeAll()
        onClose()
        if shouldRestore, let previousApp,
           previousApp.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            previousApp.activate()
        }
        delivery.cancelPendingCapture()
    }
}
