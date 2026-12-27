import AppKit

extension QuickShotSession {
    var isWaitingForSelection: Bool {
        onClose != nil && scrolling == nil && windowCapture == nil
            && windows.allSatisfy { $0.canvas.isWaitingForSelection }
    }

    var canSample: Bool { isWaitingForSelection && !extending }

    func configureTargets(in window: QuickShotWindow, on screen: NSScreen) {
        let display = CGSpace.flip(screen.frame)
        window.canvas.windowTarget = { [weak self] point in
            self?.windowTargets.target(at: point, from: display)
        }
        guard selectionMode.allowsWindows else { return }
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
        guard selectionMode.allowsWindows, isWaitingForSelection,
            !windows.contains(where: { $0.canvas.isTrackingPointer })
        else { return }
        extending = held
        if !held, let display = windowSelection.display,
            let screen = NSScreen.screens.first(where: { CGSpace.flip($0.frame) == display })
        {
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
        guard scrolling == nil else { return }
        magnifier.update(at: pointer)
        guard selectionMode.allowsWindows, windows.first?.canvas.fixed == false else { return }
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

    func presentWindowCapture(_ image: ShotPlacedBitmap, on screen: NSScreen) {
        guard onClose != nil else { return }
        if delivery.completesOnSelect {
            let crop = ShotCrop(
                bitmap: image.bitmap, rect: CGRect(origin: .zero, size: image.bitmap.size),
                history: AnnotationHistory())
            return delivery.completeSelection(crop, on: nil)
        }
        let previous = windows
        windows.removeAll()
        let display = CGSpace.flip(screen.frame)
        let frame = image.frame.offsetBy(dx: -display.minX, dy: -display.minY)
        addWindow(for: screen, bitmap: image.bitmap, previewFrame: frame)
        present()
        previous.forEach(dismiss)
    }
}
