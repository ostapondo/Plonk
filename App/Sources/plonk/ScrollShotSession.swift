import AppKit
import os

@MainActor
final class ScrollShotSession {
    private static let log = Logger(subsystem: "dev.plonk.app", category: "ScrollCapture")
    let region: CGRect
    let source: CGRect
    let view: ScrollShotView
    private var input: ScrollShotInput
    private var inputTap: EventTap?
    private var controls: ScrollShotControls?
    private var progress: ScrollShotProgress
    private let endProbe = ScrollShotEndProbe()
    private var automaticCycle: ScrollShotAutoCycle?
    private var automaticTarget: (point: CGPoint, windowNumber: Int, wheelSource: CGEventSource)?
    private var automaticTimer: Timer?
    private var snapshot: ScrollShotImage?
    private var capture: Task<Void, Never>?
    private var firstFrameTimeout: Task<Void, Never>?
    private var generation: Task<Void, Never>?
    private var closed = false
    private var frameValidAfter: UInt64 = 0
    var onCancel: (() -> Void)?
    var onRestoreSelection: (() -> Void)?
    var onFinish: ((CGImage, QuickShotOutput) -> Void)?

    init(
        frame: CGRect, source: CGRect, sourceOnDesktop: CGRect, safeArea: CGRect, region: CGRect,
        defaultMode: ShotScrollMode
    ) {
        self.region = region
        self.source = source
        progress = ScrollShotProgress(defaultMode: defaultMode)
        let view = ScrollShotView(frame: frame, selection: source, safeArea: safeArea)
        self.view = view
        let controlsFrame = view.toolbarFrame.offsetBy(
            dx: sourceOnDesktop.minX - source.minX,
            dy: sourceOnDesktop.minY - source.minY)
        input = ScrollShotInput(region: sourceOnDesktop, controls: controlsFrame)
        view.onAction = { [weak self] in self?.perform($0) }
        view.onSelectMode = { [weak self] in self?.selectMode($0) }
        view.update(progress)
    }

    func installInputTap() -> Bool {
        inputTap = EventTap(mask: ScrollShotInput.mask, options: .defaultTap, name: "scrolling-capture") {
            [weak self] type, event in
            MainActor.assumeIsolated {
                guard let self else { return Unmanaged.passUnretained(event) }
                return self.routeInput(type, event)
            }
        }
        return inputTap != nil
    }

    func showControls(over window: QuickShotWindow) {
        let controls = ScrollShotControls(toolbar: view.toolbar, frame: CGSpace.flip(input.controls), over: window)
        self.controls = controls
        if window.isVisible { controls.orderFrontRegardless() }
    }

    func start(displayID: CGDirectDisplayID) {
        let pixels = region.size
        let source = self.source
        capture = Task { [weak self] in
            _ = try? await ScrollShotCapture.run(displayID: displayID, source: source, pixels: pixels) {
                [weak self] frameTime in
                self?.checkFrame(at: frameTime)
            } onFrame: { [weak self] update, snapshot, preview, frameTime, check in
                self?.receive(update, snapshot: snapshot, preview: preview, frameTime: frameTime, check: check) ?? .stop
            }
            guard !Task.isCancelled else { return }
            self?.interrupted()
        }
        firstFrameTimeout = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(3)) } catch { return }
            self?.interrupted(reason: "firstFrameTimeout")
        }
    }

    func handleKey(_ event: NSEvent) -> Bool {
        guard !closed, !view.isModeMenuOpen else { return false }
        let command = ShotKeyCommand(
            keyCode: Int(event.keyCode), characters: event.charactersIgnoringModifiers,
            flags: event.modifierFlags, repeating: event.isARepeat)
        switch command {
        case .cancel: perform(.cancel)
        case .copy: perform(.output(.copy))
        case .toggleScrolling: selectMode(progress.mode.other)
        default: break
        }
        return true
    }

    func close() {
        guard !closed else { return }
        closed = true
        stopCapture()
        view.dismissModeMenu()
        view.toolbar.dismissTooltip()
        controls?.orderOut(nil)
        controls = nil
        inputTap = nil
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

    private func checkFrame(at frameTime: UInt64) -> ScrollShotCapture.Check? {
        guard !closed, progress.isCapturing, !view.isModeMenuOpen, frameTime > frameValidAfter else { return nil }
        var observation: ScrollShotAutoCycle.Observation?
        if progress.mode == .automatic {
            guard automaticCycle?.hasTimedOut(at: mach_absolute_time()) == false,
                let check = automaticCycle?.observe(displayTime: frameTime)
            else { return nil }
            observation = check
        }
        return .init(revision: frameValidAfter, requiresReference: progress.requiresReference, automatic: observation)
    }

    private func receive(
        _ update: ScrollShotStitcher.Update, snapshot: ScrollShotImage?, preview: CGImage?,
        frameTime: UInt64, check: ScrollShotCapture.Check
    ) -> ScrollShotCapture.Disposition {
        guard !closed, progress.isCapturing else { return .stop }
        guard check.revision == frameValidAfter, check.requiresReference == progress.requiresReference else {
            return .discard
        }
        if let automaticTarget, windowNumber(at: automaticTarget.point) != automaticTarget.windowNumber {
            automaticTargetLeft()
            return .discard
        }
        let end = endProbe.evaluate(update, observation: check.automatic, displayTime: frameTime)
        let stop = progress.receive(update, observation: check.automatic, end: end)
        if let stop { HUD.shared.show(stop == .stalled ? .shotScrollStalled : .shotScrollRecoveryNeeded) }
        if let observation = check.automatic {
            Self.log.debug(
                "frame=\(frameTime) points=\(observation.points) result=\(String(describing: update), privacy: .public)"
            )
            if let stop {
                Self.log.debug("stop=\(stop.rawValue, privacy: .public)")
            } else if progress.phase == .limit {
                Self.log.debug("stop=imageLimit")
            } else {
                automaticCycle?.resolve(
                    retry: progress.phase == .retrying, displayTime: frameTime,
                    now: mach_absolute_time())
            }
        }
        if let snapshot {
            firstFrameTimeout?.cancel()
            firstFrameTimeout = nil
            self.snapshot = snapshot
            if let preview {
                view.updatePreview(preview, size: CGSize(width: snapshot.width, height: snapshot.height))
            }
        }
        updateControls()
        return progress.isCapturing ? .keep : .stop
    }

    private func interrupted(reason: String = "streamEnded") {
        guard !closed, progress.isCapturing else { return }
        Self.log.debug("stop=\(reason, privacy: .public)")
        stopCapture()
        if progress.interrupt() == .restoreSelection {
            onRestoreSelection?()
            HUD.shared.show(.shotScrollFailed)
        } else {
            updateControls()
            HUD.shared.show(.shotScrollCaptureInterrupted)
        }
    }

    private func perform(_ action: QuickShotToolbar.Action) {
        guard !closed else { return }
        switch action {
        case .cancel: onCancel?()
        case .output(let output): finish(output: output)
        case .scroll: selectMode(progress.mode.other)
        default: break
        }
    }

    private func finish(output: QuickShotOutput) {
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

    private func routeInput(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        switch input.route(type, event, progress: progress, menuIsOpen: view.isModeMenuOpen) {
        case .pass:
            if type == .scrollWheel, progress.canPassManualScroll {
                progress.resumedManualInput()
                endProbe.manualScroll(event)
            }
            return Unmanaged.passUnretained(event)
        case .block:
            if type == .mouseMoved { view.toolbar.dismissTooltip() }
            return nil
        case .openModeMenu:
            let point = CGSpace.flip(event.location)
            DispatchQueue.main.async { [weak self] in
                guard let self, !closed, !view.isModeMenuOpen, progress.canOpenModeMenu else { return }
                frameValidAfter = mach_absolute_time()
                view.showModeMenu(at: point)
                frameValidAfter = mach_absolute_time()
                endProbe.invalidate()
                automaticCycle?.resume(at: frameValidAfter)
                updateControls()
            }
            return nil
        }
    }

    private func selectMode(_ mode: ShotScrollMode) {
        guard !closed, mode != progress.mode, progress.canSwitch(to: mode) else { return }
        frameValidAfter = mach_absolute_time()
        endProbe.track(nil)
        progress.select(mode)
        if !view.isModeMenuOpen { updateControls() }
    }

    private func updateControls() {
        if !closed, progress.mode == .automatic, progress.isCapturing {
            if automaticTimer == nil { startAutomatic() }
        } else {
            stopAutomatic()
        }
        view.update(progress)
    }

    private func windowNumber(at point: CGPoint) -> Int {
        NSWindow.windowNumber(at: CGSpace.flip(point), belowWindowWithWindowNumber: 0)
    }

    private func startAutomatic() {
        guard let wheelSource = ScrollShotInput.makeAutomaticWheelSource(), let point = input.automaticPoint,
            let target = CGWindowID(exactly: windowNumber(at: point)),
            WindowServer.screenshotWindows().contains(where: { $0.id == target })
        else {
            automaticTargetLeft()
            return
        }
        automaticTarget = (point, Int(target), wheelSource)
        endProbe.track(point)
        automaticCycle = ScrollShotAutoCycle(height: source.height, now: mach_absolute_time())
        let timer = Timer(timeInterval: 1.0 / Double(ScrollShotAutoCycle.ticksPerSecond), repeats: true) {
            [weak self] _ in
            MainActor.assumeIsolated { self?.postAutomaticWheel() }
        }
        automaticTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func postAutomaticWheel() {
        guard !closed, progress.mode == .automatic, !view.isModeMenuOpen, let target = automaticTarget else { return }
        guard windowNumber(at: target.point) == target.windowNumber else {
            automaticTargetLeft()
            return
        }
        if automaticCycle?.hasTimedOut(at: mach_absolute_time()) == true {
            interrupted(reason: "frameTimeout")
            return
        }
        guard progress.canPostAutomatically, let points = automaticCycle?.nextDelta(),
            let event = ScrollShotInput.automaticWheel(delta: points, at: target.point, source: target.wheelSource)
        else { return }
        event.post(tap: .cgSessionEventTap)
        automaticCycle?.didPost(points, at: mach_absolute_time())
    }

    private func automaticTargetLeft() {
        Self.log.debug("stop=targetLeft")
        frameValidAfter = mach_absolute_time()
        endProbe.track(nil)
        progress.targetLeft()
        stopAutomatic()
        view.update(progress)
    }

    private func stopAutomatic() {
        automaticTimer?.invalidate()
        automaticTimer = nil
        automaticTarget = nil
        automaticCycle = nil
    }
}
