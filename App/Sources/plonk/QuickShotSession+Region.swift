import AppKit

extension QuickShotSession {
    /// Plonk's own windows stay up: the capture leaves them out, so nothing flickers.
    func captureDisplays(_ screens: [NSScreen], selectingEntireDisplay: Bool = false) {
        if !selectingEntireDisplay {
            windowTargets = ShotWindowTargets(windows: WindowServer.screenshotWindows())
            snapping = !delivery.completesOnSelect
        }
        captureTask = Task { [weak self] in
            do {
                let bitmaps = try await ShotDisplayCapture.capture(screens)
                try Task.checkCancellation()
                guard let self, onClose != nil else { return }
                guard !hasSwitchedApps else { return cancelOnAppSwitch() }
                for (screen, bitmap) in zip(screens, bitmaps) {
                    let window = addWindow(for: screen, bitmap: bitmap, fixed: false)
                    if !selectingEntireDisplay { configureTargets(in: window, on: screen) }
                }
                if selectingEntireDisplay, let window = windows.first { selectEntireDisplay(in: window) }
                present()
            } catch {
                guard let self, onClose != nil else { return }
                captureFailed()
            }
        }
    }

    var isWaitingForSelection: Bool {
        windowCapture == nil && windows.allSatisfy { $0.canvas.isWaitingForSelection }
    }

    var canSample: Bool { isWaitingForSelection && !extending }

    func configureTargets(in window: QuickShotWindow, on screen: NSScreen) {
        let display = CGSpace.flip(screen.frame)
        window.canvas.windowTarget = { [weak self] point in
            self?.windowTargets.target(at: point, from: display)
        }
        guard snapping else { return }
        var tips: [LocalizedStringResource] = [.shotSelectDisplayHint, .shotSelectMultipleWindowsHint]
        if window.restorableRegion != nil { tips.append(.shotRestoreRegionHint) }
        tips.append(.shotCopyColorHint)
        window.canvas.hint?.setTips(tips)
        window.canvas.onWindowClick = { [weak self] id, adding, shiftHeld in
            guard let self, isWaitingForSelection else { return }
            if let id {
                if !adding { return captureWindows([id], on: screen) }
                windowSelection.toggle(id, on: display)
            }
            shiftChanged(held: shiftHeld)
        }
    }

    func shiftChanged(held: Bool) {
        guard snapping, isWaitingForSelection, !windows.contains(where: { $0.canvas.isTrackingPointer }) else { return }
        extending = held
        if !held, let display = windowSelection.display,
           let screen = NSScreen.screens.first(where: { CGSpace.flip($0.frame) == display }) {
            return captureWindows(windowSelection.take(), on: screen)
        }
        updateSelectionHints()
    }

    func updateSelectionHints() {
        let waiting = isWaitingForSelection
        for window in windows {
            window.canvas.hint?.isHidden = !waiting
            window.canvas.hint?.showWindowSelection(count: waiting && extending ? windowSelection.ids.count : nil)
        }
        updatePointer(at: NSEvent.mouseLocation)
    }

    func updatePointer(at pointer: CGPoint) {
        magnifier.update(at: pointer)
        guard snapping else { return }
        let waiting = isWaitingForSelection
        if waiting && windows.contains(where: { $0.canvas.isTrackingPointer }) { return }
        for window in windows {
            let display = CGSpace.flip(window.frame)
            var outlines = QuickShotBackdrop(selection: nil)
            if waiting, windowSelection.accepts(display) {
                outlines.extending = extending
                if !windowSelection.ids.isEmpty {
                    outlines.selected = windowTargets.highlights(for: windowSelection.ids, on: display)
                }
                if NSMouseInRect(pointer, window.frame, false) {
                    outlines.hover = windowTargets.highlight(at: window.canvasPoint(at: pointer), on: display)
                }
            }
            window.canvas.windowOutlines = outlines
        }
    }

    private func captureWindows(_ ids: Set<CGWindowID>, on screen: NSScreen) {
        let targets = windowTargets.selected(ids)
        guard !targets.isEmpty, targets.count == ids.count else { return updateSelectionHints() }
        let batch = ShotWindowCaptureBatch(entries: targets)
        windowCapture = batch
        extending = false
        updateSelectionHints()
        batch.start { [weak self, weak batch] result in
            guard let self, onClose != nil, windowCapture === batch else { return }
            windowCapture = nil
            switch result {
            case .captured(let image):
                HUD.shared.dismiss()
                presentWindowCapture(image, on: screen)
            case .failed(let closed):
                for id in closed { windowTargets.exclude(id) }
                updateSelectionHints()
                HUD.shared.show(.shotWindowCaptureFailed)
            }
        }
    }

    func preparePickedWindow(_ image: NSImage, candidates: [WindowServer.Window], at point: CGPoint) {
        guard let bitmap = ShotBitmap(capture: image), let screen = ScreenIdentity.screen(at: point) else {
            return captureFailed()
        }
        let location = CGSpace.flip(point)
        let bounds = candidates.first { $0.bounds.contains(location) }?.bounds
        let fallback = CGSpace.flip(screen.visibleFrame)
        DispatchQueue.global(qos: .userInitiated).async {
            let frame = bounds.map { ShotPlacedBitmap.layer(bitmap, windowBounds: $0).frame }
                ?? CGRect(x: fallback.midX - bitmap.displaySize.width / 2,
                          y: fallback.midY - bitmap.displaySize.height / 2,
                          width: bitmap.displaySize.width, height: bitmap.displaySize.height)
            let placed = ShotPlacedBitmap.composite([ShotPlacedBitmap(bitmap: bitmap, frame: frame)])
            DispatchQueue.main.async { [weak self] in
                guard let self, onClose != nil else { return }
                guard let placed, let screen = ScreenIdentity.screen(at: point) else { return captureFailed() }
                presentWindowCapture(placed, on: screen)
            }
        }
    }

    func presentWindowCapture(_ image: ShotPlacedBitmap, on screen: NSScreen) {
        let previous = windows
        windows.removeAll()
        snapping = false
        let window = addWindow(for: screen, bitmap: image.bitmap, fixed: true)
        let display = CGSpace.flip(screen.frame)
        window.canvas.preferredPreview = image.frame.offsetBy(dx: -display.minX, dy: -display.minY)
        window.canvas.refresh()
        selectionReady(in: window)
        present()
        previous.forEach(dismiss)
    }
}
