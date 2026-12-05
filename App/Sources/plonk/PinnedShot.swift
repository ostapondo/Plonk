import AppKit

@MainActor
final class PinnedShot: NSObject, NSWindowDelegate {
    typealias Repin = (PinnedShotDocument) -> Bool
    typealias OpenEditor = (PinnedShotDocument, @escaping Repin) -> Bool

    let panel: PinnedShotPanel
    private let source: PinnedShotSource
    private let annotationDefaults: () -> AnnotationStyles
    private let folder: () -> String
    private let onSave: (String) -> Void
    private let onUnpin: (PinnedShotDocument, PinnedShotGeometry.Placement) -> Bool
    private let onClose: (PinnedShot) -> Void
    private var document: PinnedShotDocument?
    private var latestFrame: CGImage
    private var stream: PinnedShotStream?
    private var starting: Task<Void, Never>?
    private var receiving: Task<Void, Never>?

    init(source: PinnedShotSource, placement: PinnedShotGeometry.Placement, document: PinnedShotDocument?,
         firstFrame: CGImage, stream: PinnedShotStream?, annotationDefaults: @escaping () -> AnnotationStyles,
         folder: @escaping () -> String, onSave: @escaping (String) -> Void,
         onUnpin: @escaping (PinnedShotDocument, PinnedShotGeometry.Placement) -> Bool,
         onClose: @escaping (PinnedShot) -> Void) {
        self.source = source
        self.document = document
        self.annotationDefaults = annotationDefaults
        self.folder = folder
        self.onSave = onSave
        self.onUnpin = onUnpin
        self.onClose = onClose
        latestFrame = firstFrame
        panel = PinnedShotPanel(placement: placement, originalSize: source.rect.size,
                                mode: stream == nil ? .still : .live)
        super.init()
        panel.delegate = self
        panel.display(firstFrame)
        panel.onClose = { [weak self] in self?.requestClose() }
        panel.onUnpin = { [weak self] in self?.unpin() }
        panel.makeMenu = { [weak self] in self?.makeMenu() }
        if let stream { receive(stream, firstFrame: firstFrame) }
    }

    private func receive(_ stream: PinnedShotStream, firstFrame: CGImage) {
        self.stream = stream
        panel.mode = .live
        update(firstFrame)
        receiving = Task { [weak self] in
            await stream.deliverFrames { [weak self] in self?.update($0) }
        }
    }

    private func update(_ frame: CGImage) {
        latestFrame = frame
        panel.display(frame)
    }

    private func stopStream() {
        receiving?.cancel()
        receiving = nil
        stream?.stop()
        stream = nil
    }

    func windowWillClose(_ notification: Notification) {
        starting?.cancel()
        starting = nil
        stopStream()
        onClose(self)
    }

    private func changeMode(to mode: ShotPinMode) {
        guard panel.mode != mode, starting == nil, panel.attachedSheet == nil else { return }
        switch mode {
        case .still:
            // Keep the original editable screenshot if it carried marks before going live.
            let bitmap = ShotBitmap(image: latestFrame, displaySize: source.rect.size)
            let still: PinnedShotDocument
            if let document, document.hasUnsavedAnnotations {
                still = document
            } else {
                guard let crop = ShotCrop(bitmap: bitmap, rect: CGRect(origin: .zero, size: bitmap.size),
                                          history: .init()) else { return }
                still = PinnedShotDocument(crop: crop, annotation: ShotAnnotationState(defaults: annotationDefaults()))
            }
            guard let image = still.rendered()?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }
            stopStream()
            document = still
            panel.mode = .still
            update(image)
        case .live:
            let source = source
            starting = Task { [weak self] in
                do {
                    let (stream, image) = try await PinnedShotStream.start(source: source)
                    guard let self, !Task.isCancelled else {
                        stream.stop()
                        return
                    }
                    starting = nil
                    receive(stream, firstFrame: image)
                } catch {
                    guard let self, !Task.isCancelled else { return }
                    starting = nil
                    HUD.shared.show(.shotCaptureFailed)
                }
            }
        }
    }

    private func unpin() {
        guard panel.mode == .still, let document, panel.attachedSheet == nil else { return }
        let saved = PinnedShotGeometry.Placement(frame: panel.frame, percent: panel.percent)
        if onUnpin(document, saved) { panel.close() }
    }

    private func requestClose() {
        guard panel.attachedSheet == nil else { return }
        guard panel.mode == .still, document?.hasUnsavedAnnotations == true else {
            panel.close()
            return
        }
        starting?.cancel()
        starting = nil
        // A floating nonactivating panel can have keys while Plonk is inactive.
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        let alert = NSAlert()
        alert.messageText = String(localized: .shotPinSaveChanges)
        alert.addButton(withTitle: String(localized: .commonSave))
        alert.addButton(withTitle: String(localized: .shotPinDiscard))
        alert.addButton(withTitle: String(localized: .commonCancel)).keyEquivalent = "\u{1b}"
        alert.beginSheetModal(for: panel) { [weak self] response in
            switch response {
            case .alertFirstButtonReturn: self?.saveBeforeClosing()
            case .alertSecondButtonReturn: self?.panel.close()
            default: break
            }
        }
    }

    private func saveBeforeClosing() {
        guard let image = document?.rendered() else {
            HUD.shared.show(.shotEditorRenderFailed)
            return
        }
        let save = ShotSavePanel.make(in: folder())
        save.beginSheetModal(for: panel) { [weak self] response in
            guard let self, response == .OK, let url = save.url else { return }
            guard let path = ScreenshotManager.save(image, to: .path(url.path)) else {
                HUD.shared.show(.shotEditorWriteFailed)
                return
            }
            onSave(path)
            panel.close()
        }
    }

    private func makeMenu() -> NSMenu? {
        guard panel.attachedSheet == nil else { return nil }
        let menu = NSMenu()
        let close = item(String(localized: .editClose), #selector(closeFromMenu), key: "w")
        close.keyEquivalentModifierMask = .command
        menu.addItem(close)
        if panel.mode == .still {
            let unpin = item(String(localized: .shotPinUnpin), #selector(unpinFromMenu), key: "t")
            unpin.keyEquivalentModifierMask = []
            menu.addItem(unpin)
        }
        menu.addItem(.separator())
        for percent in [50, 100, 150] {
            let zoom = item(PinnedShotControls.percentage(percent), #selector(zoomFromMenu(_:)))
            zoom.tag = percent
            menu.addItem(zoom)
        }
        menu.addItem(.separator())
        for mode in ShotPinMode.allCases {
            let choice = item(String(localized: mode.title), #selector(modeFromMenu(_:)))
            choice.representedObject = mode.rawValue
            choice.state = panel.mode == mode ? .on : .off
            menu.addItem(choice)
        }
        return menu
    }

    private func item(_ title: String, _ selector: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: selector, keyEquivalent: key)
        item.target = self
        return item
    }

    @objc private func closeFromMenu() { requestClose() }
    @objc private func unpinFromMenu() { unpin() }
    @objc private func zoomFromMenu(_ sender: NSMenuItem) { panel.zoomToPreset(sender.tag) }
    @objc private func modeFromMenu(_ sender: NSMenuItem) {
        guard let value = sender.representedObject as? String, let mode = ShotPinMode(rawValue: value) else { return }
        changeMode(to: mode)
    }
}
