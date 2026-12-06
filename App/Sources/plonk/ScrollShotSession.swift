import AppKit

@MainActor
final class ScrollShotSession {
    let region: CGRect
    let source: CGRect
    let view: ScrollShotView
    private let targets: [WindowServer.Window]
    private var progress = ScrollShotProgress()
    private var snapshot: ScrollShotImage?
    private var capture: Task<Void, Never>?
    private var firstFrameTimeout: Task<Void, Never>?
    private var generation: Task<Void, Never>?
    private var closed = false
    var onCancel: (() -> Void)?
    var onFinish: ((CGImage, QuickShotOutput?) -> Void)?

    init(frame: CGRect, source: CGRect, safeArea: CGRect, region: CGRect) {
        self.region = region
        self.source = source
        targets = WindowServer.screenshotWindows()
        view = ScrollShotView(frame: frame, selection: source, safeArea: safeArea)
        view.onAction = { [weak self] in self?.perform($0) }
        view.onWheel = { [weak self] in self?.forwardWheel($0) }
    }

    func start(displayID: CGDirectDisplayID) {
        let pixels = region.size
        let source = self.source
        capture = Task { [weak self] in
            _ = try? await ScrollShotCapture.run(displayID: displayID, source: source, pixels: pixels) {
                [weak self] update, snapshot, preview in
                self?.receive(update, snapshot: snapshot, preview: preview)
            }
            guard !Task.isCancelled else { return }
            self?.interrupted()
        }
        firstFrameTimeout = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(3)) } catch { return }
            self?.interrupted()
        }
    }

    func handleKey(_ event: NSEvent) {
        let command = ShotKeyCommand(keyCode: Int(event.keyCode), characters: event.charactersIgnoringModifiers,
                                     flags: event.modifierFlags, repeating: event.isARepeat)
        switch command {
        case .cancel: onCancel?()
        case .copy: finish(output: nil)
        default: break
        }
    }

    func close() {
        closed = true
        stopCapture()
        generation?.cancel()
        generation = nil
    }

    private func stopCapture() {
        firstFrameTimeout?.cancel()
        firstFrameTimeout = nil
        capture?.cancel()
        capture = nil
    }

    private func receive(_ update: ScrollShotStitcher.Update, snapshot: ScrollShotImage?, preview: CGImage?) {
        guard !closed, progress.isCapturing else { return }
        progress.receive(update)
        if let snapshot {
            firstFrameTimeout?.cancel()
            firstFrameTimeout = nil
            self.snapshot = snapshot
            if let preview {
                view.updatePreview(preview, size: CGSize(width: snapshot.width, height: snapshot.height))
            }
        }
        view.setOutputEnabled(progress.canOutput)
    }

    private func interrupted() {
        guard !closed, progress.isCapturing else { return }
        stopCapture()
        if progress.interrupt() == .restoreSelection {
            onCancel?()
            HUD.shared.show(.shotScrollFailed)
        }
    }

    private func perform(_ action: QuickShotToolbar.Action) {
        switch action {
        case .cancel: onCancel?()
        case .output(let output): finish(output: output)
        default: break
        }
    }

    private func finish(output: QuickShotOutput?) {
        guard !closed, let snapshot, progress.beginOutput() else { return }
        view.setOutputEnabled(false)
        stopCapture()
        generation = Task { [weak self] in
            let render = Task.detached(priority: .userInitiated) { snapshot.render() }
            let image = await withTaskCancellationHandler {
                await render.value
            } onCancel: {
                render.cancel()
            }
            guard !Task.isCancelled, let self, !closed else { return }
            guard let image else {
                onCancel?()
                HUD.shared.show(.shotEditorRenderFailed)
                return
            }
            onFinish?(image, output)
        }
    }

    private func forwardWheel(_ event: NSEvent) {
        guard !closed, progress.canForwardScroll,
              event.scrollingDeltaY != 0 || event.scrollingDeltaX == 0,
              source.contains(view.convert(event.locationInWindow, from: nil)),
              let event = event.cgEvent?.copy(),
              let target = targets.first(where: { $0.bounds.contains(event.location) }) else { return }
        // Preserve vertical wheel and touchpad phases, while dropping horizontal components.
        event.setIntegerValueField(.scrollWheelEventDeltaAxis2, value: 0)
        event.setIntegerValueField(.scrollWheelEventFixedPtDeltaAxis2, value: 0)
        event.setIntegerValueField(.scrollWheelEventPointDeltaAxis2, value: 0)
        event.postToPid(target.pid)
    }
}
