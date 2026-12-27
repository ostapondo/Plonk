import AppKit

// What the /shot routes need from the app: a capture, and somewhere to put the
// result. ShotRoutes decides what to answer; none of it can happen without
// AppKit, so the doing stays here.

extension AppDelegate {
    func setupShotRoutes() {
        let shots = router.shots
        shots.didSave = { [weak self] path in
            self?.model.shotStatus = String(localized: .hudSavedTo(path))
        }
        shots.announce = { text, path in
            HUD.shared.show(text, image: path.flatMap { NSImage(contentsOfFile: $0) })
        }
        shots.capture = { [weak self] mode, annotate, done in
            guard let self else { return done(nil) }
            runCapture(mode, openEditor: annotate, completion: done)
        }
        shots.captureText = { [weak self] mode, done in
            guard let self else { return done(nil) }
            if mode == .region {
                startQuickShot(.region, onImage: done)
            } else {
                runCapture(mode, openEditor: false, completion: done)
            }
        }
        shots.captureWindow = { [weak self] query, annotate, done in
            guard let self else { return done(.failure(.shuttingDown)) }
            runWindowCapture(query, openEditor: annotate, completion: done)
        }
    }

    /// A window named rather than pointed at. Plonk's own windows stay where
    /// they are: only the target window is photographed, so nothing of ours can
    /// fall into the frame, and there is no flicker to hide.
    func runWindowCapture(
        _ query: WindowCapture.Query, openEditor: Bool,
        completion: @escaping (Result<NSImage, WindowCapture.Failure>) -> Void
    ) {
        WindowCapture.capture(query) { [weak self] result in
            if case .success(let image) = result, openEditor {
                self?.presenter.showShotEditor(image: image)
            }
            completion(result)
        }
    }

    /// Region capture straight into recognition: the text lands on the
    /// clipboard, and the HUD shows what was read so a bad crop is obvious
    /// without pasting it somewhere first.
    func captureText() {
        startQuickShot(.region) { [weak self] image in
            guard let self, let image else { return }
            recognizeShotText(image)
        }
    }

    private func recognizeShotText(_ image: NSImage) {
        TextExtractor.recognize(in: image, languages: store.config.textLanguages) { result in
            switch result {
            case .failure(let error):
                HUD.shared.show(error.localizedDescription)
            case .success(let lines):
                let text = TextExtractor.joined(lines)
                guard !text.isEmpty else {
                    HUD.shared.show(.hudNoTextFound)
                    return
                }
                NSPasteboard.general.replaceContents(with: text)
                HUD.shared.show(
                    String(
                        localized: .hudCopied(
                            text.prefix(80)
                                + (text.count > 80 ? "…" : ""))))
            }
        }
    }

    func capture(_ mode: CaptureMode) {
        startQuickShot(mode)
    }

    private func startQuickShot(_ mode: CaptureMode, onImage: ((NSImage?) -> Void)? = nil) {
        guard quickShot == nil, captureDepth == 0 else {
            onImage?(nil)
            return
        }
        guard CGPreflightScreenCaptureAccess() else {
            // The permission request may wait for the user to answer.
            DispatchQueue.global(qos: .userInitiated).async { _ = CGRequestScreenCaptureAccess() }
            HUD.shared.show(.shotCaptureFailed)
            onImage?(nil)
            return
        }
        MainActor.assumeIsolated { beginQuickShot(mode, onImage: onImage) }
    }

    @MainActor private func beginQuickShot(_ mode: CaptureMode, onImage: ((NSImage?) -> Void)?) {
        let previousWindow = NSApp.keyWindow
        let previousApp = NSWorkspace.shared.frontmostApplication
        hotkeys.setSuspended(true) { action, shortcut in
            action == .captureRegion && ShotKeyCommand(hotkey: shortcut) == nil
        }
        HUD.shared.dismiss()
        suspendCaptureOverlays()
        let session = QuickShotSession(
            mode: mode, previousApp: previousApp, model: model, lastRegion: lastShotRegion,
            rememberRegion: { [weak self] in self?.lastShotRegion = $0 },
            folder: { [weak self] in
                self?.store.config.shotFolder ?? Config().shotFolder
            },
            onClose: { [weak self, weak previousWindow] in
                guard let self else { return }
                quickShot = nil
                resumeCaptureOverlays()
                if NSApp.isActive, let previousWindow, previousWindow.isVisible {
                    previousWindow.makeKey()
                }
                hotkeys.setSuspended(false)
                refreshHotkeyModel()
            },
            onEditor: { [weak self] crop, annotation in
                self?.presenter.showShotEditor(
                    image: crop.image, history: crop.history, annotation: annotation,
                    selectedID: crop.selectedHighlightID, mosaicSource: crop.mosaicSource,
                    textDraft: crop.textDraft,
                    scrollable: crop.scrollable)
            },
            onRecognize: { [weak self] image in
                self?.recognizeShotText(image)
            },
            onFinish: { [weak self] copied, path in
                self?.finishShot(copied: copied, path: path)
            }, onImage: onImage, pinMode: mode == .screen ? nil : model.config.shotPinMode,
            onPin: { [weak self] mode, source, document in
                guard let self else { return false }
                return await pins.pin(mode, source: source, document: document)
            })
        quickShot = session
        session.begin()
    }

    private func runCapture(_ mode: CaptureMode, openEditor: Bool, completion: @escaping (NSImage?) -> Void) {
        let finish: (NSImage?) -> Void = { [weak self] image in
            if let image, openEditor { self?.presenter.showShotEditor(image: image) }
            completion(image)
        }
        switch mode {
        case .window:
            startQuickShot(.window, onImage: finish)
        case .region, .screen:
            guard quickShot == nil else { return completion(nil) }
            let hidden = hideOwnWindows()
            let capture = mode == .region ? ScreenshotManager.selectRegion : ScreenshotManager.captureScreen
            capture { [weak self] image in
                self?.showOwnWindows(hidden)
                finish(image)
            }
        }
    }

    /// Everything Plonk has on screen, ordered out so it cannot end up in a
    /// capture: settings and editors, but also the crosshairs and any pinned
    /// crop, which are floating over exactly the area being photographed.
    func hideOwnWindows() -> [NSWindow] {
        suspendCaptureOverlays()
        statusPanel.close()
        let hidden = (presenter.visible + pinnedWindows + [guidePanel].compactMap { $0 })
            .filter { $0.isVisible }
        hidden.forEach { $0.orderOut(nil) }
        return hidden
    }

    func showOwnWindows(_ hidden: [NSWindow]) {
        hidden.forEach { $0.orderFront(nil) }
        resumeCaptureOverlays()
    }

    private func suspendCaptureOverlays() {
        captureDepth += 1
        mouse.suspend()
    }

    private func resumeCaptureOverlays() {
        captureDepth = max(0, captureDepth - 1)
        guard captureDepth == 0 else { return }
        mouse.resume()
    }

    func finishShot(copied: Bool, path: String?) {
        if let path, store.config.shotCopyToClipboard, !copied,
            let saved = NSImage(contentsOfFile: path)
        {
            ScreenshotManager.copyToClipboard(saved)
        }
        model.shotStatus = String(localized: path.map { .hudSavedTo($0) } ?? .hudCopiedToClipboard)
    }
}
