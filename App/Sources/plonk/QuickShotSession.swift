import AppKit

@MainActor
final class QuickShotSession: NSObject {
    private let previousApp: NSRunningApplication?
    private let model: AppModel
    private let lastRegion: ShotRegionRecord?
    private let annotation: ShotAnnotationState
    let delivery: QuickShotDelivery
    var onClose: (() -> Void)?
    var windows: [QuickShotWindow] = []
    private var inputMonitor: Any?
    var windowTargets = ShotWindowTargets(frontToBack: [])
    var windowSelection = ShotWindowSelection()
    var windowCapture: ShotWindowCaptureBatch?
    var snapping = false
    var extending = false
    lazy var magnifier = QuickShotMagnifierTracker(windows: { [weak self] in self?.windows ?? [] },
                                                   isWaiting: { [weak self] in self?.canSample ?? false })
    private var pickerMonitor: Any?
    private var picker: Process?
    private var pickLocation: CGPoint?
    var captureTask: Task<Void, Never>?

    init(previousApp: NSRunningApplication?, model: AppModel, lastRegion: ShotRegionRecord?,
         rememberRegion: @escaping (ShotRegionRecord) -> Void, folder: @escaping () -> String,
         onClose: @escaping () -> Void,
         onEditor: @escaping (ShotCrop, ShotAnnotationState) -> Void,
         onFinish: @escaping (Bool, String?) -> Void, onImage: ((NSImage?) -> Void)? = nil,
         pinMode: ShotPinMode? = nil, onPin: QuickShotDelivery.Pin? = nil) {
        self.previousApp = previousApp
        self.model = model
        self.lastRegion = lastRegion
        annotation = ShotAnnotationState(defaults: model.config.shotAnnotationStyles)
        delivery = QuickShotDelivery(folder: folder, annotation: annotation, rememberRegion: rememberRegion,
                                     onEditor: onEditor, onFinish: onFinish,
                                     afterCapture: model.config.shotAfterCapture, onImage: onImage,
                                     pinMode: pinMode, onPin: onPin)
        self.onClose = onClose
        super.init()
        delivery.close = { [weak self] in self?.close(restoreFocus: $0) }
        delivery.isOpen = { [weak self] in self?.onClose != nil }
    }

    func begin(_ mode: CaptureMode, screen: NSScreen?) {
        let screens = NSScreen.screens
        guard !screens.isEmpty else { return captureFailed() }
        NotificationCenter.default.addObserver(
            self, selector: #selector(cancel), name: NSApplication.didChangeScreenParametersNotification, object: NSApp
        )
        switch mode {
        case .region:
            watchForAppSwitch()
            captureDisplays(screens)
        case .window:
            // Give the window server a turn after ordering Plonk's windows out.
            DispatchQueue.main.async { [weak self] in
                guard let self, onClose != nil else { return }
                pickWindow()
            }
        case .screen:
            guard let screen else { return captureFailed() }
            watchForAppSwitch()
            // The whole display is what F gives; it is no region worth keeping for R.
            delivery.remembersRegion = false
            captureDisplays([screen], selectingEntireDisplay: true)
        }
    }
    private func watchForAppSwitch() {
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(frontmostAppChanged), name: NSWorkspace.didActivateApplicationNotification,
            object: nil
        )
    }

    private func pickWindow() {
        let candidates = WindowServer.screenshotWindows()
        pickerMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
            self?.pickLocation = event.cgEvent.map { CGSpace.flip($0.location) } ?? NSEvent.mouseLocation
        }
        picker = ScreenshotManager.pickWindow { [weak self] result in
            guard let self, onClose != nil else { return }
            stopPicker()
            switch result {
            case .captured(let image):
                preparePickedWindow(image, candidates: candidates, at: pickLocation ?? NSEvent.mouseLocation)
            case .noImage where CGPreflightScreenCaptureAccess():
                cancel()
            default:
                captureFailed()
            }
        }
    }

    private func stopPicker() {
        if let pickerMonitor { NSEvent.removeMonitor(pickerMonitor) }
        pickerMonitor = nil
        if let picker, picker.isRunning { picker.terminate() }
        picker = nil
    }

    func addWindow(for screen: NSScreen, bitmap: ShotBitmap, fixed: Bool) -> QuickShotWindow {
        let window = QuickShotWindow(frame: screen.frame, visibleFrame: screen.visibleFrame, bitmap: bitmap,
                                     fixed: fixed, model: model, annotation: annotation,
                                     regionDisplay: .init(screen: screen, bitmap: bitmap), lastRegion: lastRegion,
                                     allowsColorCopy: delivery.allowsColorCopy, pinMode: fixed ? nil : delivery.pinMode,
                                     pinDisplayID: ScreenIdentity.displayID(for: screen))
        window.isPinPending = { [weak delivery] in delivery?.isPinPending == true }
        window.canvas.onCancel = { [weak self] in self?.cancel() }
        if !fixed {
            window.onRegionPointerChange = { [weak self] point in self?.updatePointer(at: point) }
        }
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
        window.canvas.onOutput = { [weak self, weak window] action, crop in
            guard let self, let window, onClose != nil else { return }
            delivery.perform(action, crop: crop, in: window)
        }
        windows.append(window)
        return window
    }

    func selectionReady(in window: QuickShotWindow) {
        guard !delivery.completeSelection(in: window) else { return }
        windows.filter { $0 !== window }.forEach { $0.canvas.clearSelection() }
        updateSelectionHints()
    }

    func selectEntireDisplay(in window: QuickShotWindow) {
        guard windows.contains(where: { $0 === window }), !windows.contains(where: \.canvas.hasMarks) else { return }
        window.canvas.select()
        guard onClose != nil else { return }
        if window.isVisible { focus(window) }
        windows.filter { $0 !== window }.forEach(dismiss)
        windows = [window]
    }

    func present() {
        guard onClose != nil else { return }
        if inputMonitor == nil { monitorInput() }
        extending = snapping && NSEvent.modifierFlags.contains(.shift)
        updateSelectionHints()
        for window in windows {
            NotificationCenter.default.addObserver(
                self, selector: #selector(windowResignedKey), name: NSWindow.didResignKeyNotification, object: window
            )
            window.show()
        }
        if let target = windowUnderPointer ?? windows.first { focus(target) }
    }

    private func monitorInput() {
        // App switches still report while a Save As sheet holds the keyboard.
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        watchForAppSwitch()
        NotificationCenter.default.addObserver(
            self, selector: #selector(cancelOnAppSwitch), name: NSApplication.didResignActiveNotification,
            object: NSApp
        )
        inputMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.keyDown, .flagsChanged, .mouseMoved, .mouseEntered, .mouseExited,
                       .leftMouseDown, .leftMouseDragged, .leftMouseUp]
        ) { [weak self] event in
            guard let self else { return event }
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

    private var windowUnderPointer: QuickShotWindow? {
        let pointer = NSEvent.mouseLocation
        return windows.first { NSMouseInRect(pointer, $0.frame, false) }
    }

    private func focus(_ window: QuickShotWindow) {
        window.makeKey()
        window.makeFirstResponder(window.canvas)
    }

    private func handleShortcut(_ event: NSEvent) -> Bool {
        guard let window = windows.first(where: \.isKeyWindow), let command = window.shortcut(for: event) else {
            return false
        }
        if (delivery.isPinPending || windowCapture != nil || extending) && command != .cancel { return true }
        if command == .pin && (window.canvas.pinMode == nil || !window.canvas.hasSelection) { return false }
        switch command {
        case .selectDisplay:
            guard NSEvent.pressedMouseButtons & 1 == 0, let target = windowUnderPointer else { break }
            selectEntireDisplay(in: target)
            magnifier.update(at: NSEvent.mouseLocation)
        case .restoreRegion:
            // Only from an empty start, as the hint offers it: never over a selection.
            guard isWaitingForSelection, NSEvent.pressedMouseButtons & 1 == 0,
                  let target = windows.first(where: { $0.restorableRegion != nil }) else { break }
            target.canvas.select(target.restorableRegion)
            guard onClose != nil else { break }
            focus(target)
            magnifier.update(at: NSEvent.mouseLocation)
        case .copyColor:
            // Copying ends the capture, so it must not throw away marks drawn on a selection.
            if delivery.allowsColorCopy, let hex = magnifier.hex, !windows.contains(where: \.canvas.hasMarks) {
                NSPasteboard.general.replaceContents(with: hex)
                close(restoreFocus: true)
                HUD.shared.show(.hudCopied(hex))
            }
        case .zoomMagnifier(let increasing): magnifier.zoom(increasing: increasing)
        case .cancel:
            window.canvas.handle(command)
        default:
            guard !window.canvas.isTrackingPointer else { break }
            let target = windows.first { $0.canvas.hasSelection } ?? window
            target.canvas.handle(command)
        }
        return true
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

    func captureFailed() {
        cancel()
        HUD.shared.show(.shotCaptureFailed)
    }

    @objc private func cancel() { close(restoreFocus: true) }

    var hasSwitchedApps: Bool {
        guard let frontmost = NSWorkspace.shared.frontmostApplication, let previousApp else { return false }
        let pid = frontmost.processIdentifier
        return pid != previousApp.processIdentifier && pid != ProcessInfo.processInfo.processIdentifier
    }
    @objc private func frontmostAppChanged() {
        if hasSwitchedApps { cancelOnAppSwitch() }
    }

    @objc func cancelOnAppSwitch() { close(restoreFocus: false) }
    func dismiss(_ window: QuickShotWindow) {
        if let sheet = window.attachedSheet { window.endSheet(sheet, returnCode: .cancel) }
        window.orderOut(nil)
    }

    private func close(restoreFocus: Bool) {
        guard let onClose else { return }
        let shouldRestore = restoreFocus && NSApp.isActive
        self.onClose = nil
        captureTask?.cancel()
        captureTask = nil
        stopPicker()
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        if let inputMonitor { NSEvent.removeMonitor(inputMonitor) }
        inputMonitor = nil
        windowCapture?.cancel()
        windowCapture = nil
        magnifier.stop()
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
