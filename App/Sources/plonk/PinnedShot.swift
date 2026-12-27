import AppKit

@MainActor
final class PinnedShot: NSObject, NSWindowDelegate {
    typealias Repin = (PinnedShotDocument) -> Bool
    typealias OpenEditor = (PinnedShotDocument, @escaping Repin) -> Bool

    let panel: PinnedShotPanel
    private let source: PinnedShotSource
    private let annotationDefaults: () -> AnnotationStyles
    private let onUnpin: (PinnedShotDocument, PinnedShotGeometry.Placement) -> Bool
    private let onClose: (PinnedShot) -> Void
    private var document: PinnedShotDocument?
    private var latestFrame: CGImage
    private var stream: PinnedShotStream?
    private var starting: Task<Void, Never>?
    private var receiving: Task<Void, Never>?

    init(
        source: PinnedShotSource, placement: PinnedShotGeometry.Placement, document: PinnedShotDocument?,
        firstFrame: CGImage, contentSize: CGSize, stream: PinnedShotStream?,
        annotationDefaults: @escaping () -> AnnotationStyles,
        onUnpin: @escaping (PinnedShotDocument, PinnedShotGeometry.Placement) -> Bool,
        onClose: @escaping (PinnedShot) -> Void
    ) {
        self.source = source
        self.document = document
        self.annotationDefaults = annotationDefaults
        self.onUnpin = onUnpin
        self.onClose = onClose
        latestFrame = firstFrame
        panel = PinnedShotPanel(
            placement: placement, originalSize: contentSize,
            mode: stream == nil ? .still : .live)
        super.init()
        panel.delegate = self
        panel.display(firstFrame)
        panel.onUnpin = { [weak self] in self?.unpin() }
        panel.makeMenu = { [weak self] in self?.makeMenu() }
        if let stream { receive(stream, firstFrame: firstFrame, annotations: document?.renderedAnnotations()) }
    }

    private func receive(_ stream: PinnedShotStream, firstFrame: CGImage, annotations: CGImage?) {
        self.stream = stream
        panel.updateOriginalSize(source.rect.size)
        panel.displayAnnotations(annotations)
        update(firstFrame)
        panel.mode = .live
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
            let previous = document.flatMap { $0.hasUnsavedAnnotations ? $0 : nil }
            guard
                let still = previous
                    ?? PinnedShotDocument(
                        frame: latestFrame, displaySize: source.rect.size,
                        defaults: annotationDefaults),
                let rendered = still.rendered(),
                let image = rendered.cgImage(forProposedRect: nil, context: nil, hints: nil)
            else { return }
            stopStream()
            document = still
            panel.updateOriginalSize(rendered.size)
            panel.displayAnnotations(nil)
            update(image)
            panel.mode = .still
        case .live:
            let annotations = document?.renderedAnnotations()
            if let document, !document.history.annotations.isEmpty, annotations == nil {
                HUD.shared.show(.shotEditorRenderFailed)
                return
            }
            let source = source
            starting = Task { [weak self] in
                do {
                    let (stream, image) = try await PinnedShotStream.start(source: source)
                    guard let self, !Task.isCancelled else {
                        stream.stop()
                        return
                    }
                    starting = nil
                    receive(stream, firstFrame: image, annotations: annotations)
                } catch {
                    guard let self, !Task.isCancelled else { return }
                    starting = nil
                    HUD.shared.show(.shotCaptureFailed)
                }
            }
        }
    }

    private func unpin() {
        guard panel.attachedSheet == nil else { return }
        let editing =
            panel.mode == .live
            ? PinnedShotDocument(
                frame: latestFrame, displaySize: source.rect.size,
                preserving: document, defaults: annotationDefaults)
            : document
        guard let editing else { return }
        let saved = PinnedShotGeometry.Placement(frame: panel.frame, percent: panel.percent)
        if onUnpin(editing, saved) { panel.close() }
    }

    private func makeMenu() -> NSMenu? {
        guard panel.attachedSheet == nil else { return nil }
        let menu = NSMenu()
        let close = item(String(localized: .editClose), #selector(closeFromMenu), key: "w")
        close.keyEquivalentModifierMask = .command
        menu.addItem(close)
        let unpin = item(String(localized: .shotPinUnpin), #selector(unpinFromMenu), key: "t")
        unpin.keyEquivalentModifierMask = []
        menu.addItem(unpin)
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

    @objc private func closeFromMenu() { panel.performClose(nil) }
    @objc private func unpinFromMenu() { unpin() }
    @objc private func zoomFromMenu(_ sender: NSMenuItem) { panel.zoomToPreset(sender.tag) }
    @objc private func modeFromMenu(_ sender: NSMenuItem) {
        guard let value = sender.representedObject as? String, let mode = ShotPinMode(rawValue: value) else { return }
        changeMode(to: mode)
    }
}
