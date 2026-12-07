import AppKit

@MainActor
final class ScrollShotSession {
    let region: CGRect
    let source: CGRect
    let view: ScrollShotView
    private let sourceOnDesktop: CGRect
    private var progress: ScrollShotProgress
    private var automaticInput: ScrollShotAutoInput?
    private var automaticTarget: pid_t?
    private var automaticTimer: Timer?
    private var snapshot: ScrollShotImage?
    private var capture: Task<Void, Never>?
    private var firstFrameTimeout: Task<Void, Never>?
    private var generation: Task<Void, Never>?
    private var closed = false
    var onCancel: (() -> Void)?
    var onRestoreSelection: (() -> Void)?
    var onFinish: ((CGImage, QuickShotOutput?) -> Void)?

    init(frame: CGRect, source: CGRect, sourceOnDesktop: CGRect, safeArea: CGRect, region: CGRect,
         defaultMode: ShotScrollMode) {
        self.region = region
        self.source = source
        self.sourceOnDesktop = sourceOnDesktop
        progress = ScrollShotProgress(defaultMode: defaultMode)
        view = ScrollShotView(frame: frame, selection: source, safeArea: safeArea)
        view.onAction = { [weak self] in self?.perform($0) }
        view.onWheel = { [weak self] in self?.forwardWheel($0) }
        view.onSelectMode = { [weak self] in self?.selectMode($0) }
        view.update(progress)
    }

    func start(displayID: CGDirectDisplayID) {
        let pixels = region.size
        let source = self.source
        capture = Task { [weak self] in
            _ = try? await ScrollShotCapture.run(displayID: displayID, source: source, pixels: pixels) {
                [weak self] update, snapshot, preview, frameTime in
                self?.receive(update, snapshot: snapshot, preview: preview, frameTime: frameTime) ?? .stopped
            }
            guard !Task.isCancelled else { return }
            self?.interrupted()
        }
        firstFrameTimeout = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(3)) } catch { return }
            self?.interrupted()
        }
    }

    func handleKey(_ event: NSEvent) -> Bool {
        guard !view.isModeMenuOpen else { return false }
        let command = ShotKeyCommand(keyCode: Int(event.keyCode), characters: event.charactersIgnoringModifiers,
                                     flags: event.modifierFlags, repeating: event.isARepeat)
        switch command {
        case .cancel: perform(.cancel)
        case .copy: finish(output: nil)
        case .toggleScrolling: selectMode(progress.mode.other)
        default: break
        }
        return true
    }

    func close() {
        closed = true
        stopCapture()
        generation?.cancel()
        generation = nil
    }

    private func stopCapture() {
        stopAutomatic()
        firstFrameTimeout?.cancel()
        firstFrameTimeout = nil
        capture?.cancel()
        capture = nil
    }

    private func receive(_ update: ScrollShotStitcher.Update, snapshot: ScrollShotImage?, preview: CGImage?,
                         frameTime: UInt64) -> ScrollShotCapture.Sampling {
        guard !closed, progress.isCapturing else { return .stopped }
        if let automaticTarget, targetAtCenter()?.pid != automaticTarget {
            progress.targetLeft()
            updateControls()
        }
        if progress.waitsForReference(for: update) { return .awaitingReference }
        let confirmed = update == .accepted || update == .unchanged
        let attemptedScroll = confirmed && automaticInput?.confirm(through: frameTime) == true
        progress.receive(update, attemptedScroll: attemptedScroll)
        if let snapshot {
            firstFrameTimeout?.cancel()
            firstFrameTimeout = nil
            self.snapshot = snapshot
            if let preview {
                view.updatePreview(preview, size: CGSize(width: snapshot.width, height: snapshot.height))
            }
        }
        updateControls()
        if !progress.isCapturing { return .stopped }
        if progress.phase == .paused { return .awaitingReference }
        return progress.mode == .automatic ? .automatic : .manual
    }

    private func interrupted() {
        guard !closed, progress.isCapturing else { return }
        stopCapture()
        if progress.interrupt() == .restoreSelection {
            onRestoreSelection?()
            HUD.shared.show(.shotScrollFailed)
        } else {
            updateControls()
        }
    }

    private func perform(_ action: QuickShotToolbar.Action) {
        switch action {
        case .cancel: onCancel?()
        case .output(let output): finish(output: output)
        case .scroll: selectMode(progress.mode.other)
        default: break
        }
    }

    private func finish(output: QuickShotOutput?) {
        guard !closed, let snapshot, progress.beginOutput() else { return }
        stopCapture()
        view.update(progress)
        generation = Task { [weak self] in
            let render = Task.detached(priority: .userInitiated) { snapshot.render() }
            let image = await withTaskCancellationHandler {
                await render.value
            } onCancel: {
                render.cancel()
            }
            guard !Task.isCancelled, let self, !closed else { return }
            guard let image else {
                onRestoreSelection?()
                HUD.shared.show(.shotEditorRenderFailed)
                return
            }
            onFinish?(image, output)
        }
    }

    private func forwardWheel(_ event: NSEvent) {
        guard !closed, progress.canForwardScroll,
              event.scrollingDeltaY != 0 || event.scrollingDeltaX == 0,
              let input = event.cgEvent,
              sourceOnDesktop.contains(input.location),
              let delivery = ScrollShotWheel.delivery(for: input, in: sourceOnDesktop,
                                                      targets: WindowServer.screenshotWindows())
        else { return }
        delivery.event.postToPid(delivery.pid)
        progress.resumedManualInput()
        view.update(progress)
    }

    private func selectMode(_ mode: ShotScrollMode) {
        progress.select(mode)
        updateControls()
    }

    private func updateControls() {
        if progress.mode == .automatic && progress.isCapturing {
            if automaticTimer == nil { startAutomatic() }
        } else {
            stopAutomatic()
        }
        view.update(progress)
    }

    private var center: CGPoint { CGPoint(x: sourceOnDesktop.midX, y: sourceOnDesktop.midY) }

    private func targetAtCenter() -> WindowServer.Window? {
        ScrollShotWheel.target(at: center, in: WindowServer.screenshotWindows())
    }

    private func startAutomatic() {
        guard let target = targetAtCenter() else {
            progress.targetLeft()
            return
        }
        automaticTarget = target.pid
        automaticInput = ScrollShotAutoInput(height: source.height)
        let timer = Timer(timeInterval: 1.0 / Double(ScrollShotAutoInput.ticksPerSecond), repeats: true) {
            [weak self] _ in
            MainActor.assumeIsolated { self?.postAutomaticWheel() }
        }
        automaticTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func postAutomaticWheel() {
        guard !closed, progress.mode == .automatic, let automaticTarget else { return }
        guard targetAtCenter()?.pid == automaticTarget else {
            progress.targetLeft()
            updateControls()
            return
        }
        guard progress.canPostAutomatically, let points = automaticInput?.nextDelta(),
              let event = ScrollShotWheel.automatic(delta: points, at: center) else { return }
        event.postToPid(automaticTarget)
        automaticInput?.record(points, at: mach_absolute_time())
    }

    private func stopAutomatic() {
        automaticTimer?.invalidate()
        automaticTimer = nil
        automaticTarget = nil
        automaticInput = nil
    }
}
