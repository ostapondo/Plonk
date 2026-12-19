import AppKit
import ApplicationServices

extension QuickShotSession {
    func beginScrolling(in window: QuickShotWindow, displayID: CGDirectDisplayID) {
        guard onClose != nil, scrolling == nil, let region = window.canvas.scrollSelection,
              let source = window.canvas.regionFrame else { return }
        // The result opens on a fresh canvas, so marks drawn on the selection would be lost.
        let marked = windows.contains { !$0.canvas.marks.history.annotations.isEmpty || $0.canvas.marks.draft != nil }
        guard !marked else {
            HUD.shared.show(.shotScrollHasMarks)
            return
        }
        guard AXIsProcessTrusted(), CGPreflightPostEventAccess() else {
            HUD.shared.show(.shotScrollAccessibility)
            return
        }
        let minSide = CGFloat(ScrollShotStitcher.minimumSide)
        guard region.width >= minSide, region.height >= minSide else {
            HUD.shared.show(.shotScrollTooSmall)
            return
        }
        guard ScrollShotStitcher().acceptsSize(width: Int(region.width), height: Int(region.height)) else {
            HUD.shared.show(.shotScrollFailed)
            return
        }

        let origin = CGSpace.flip(window.frame).origin
        let scroll = ScrollShotSession(frame: window.canvas.bounds, source: source,
                                       sourceOnDesktop: source.offsetBy(dx: origin.x, dy: origin.y),
                                       safeArea: window.safeArea, region: region, defaultMode: model.config.shotScrollMode)
        guard scroll.installInputTap() else {
            HUD.shared.show(.shotScrollAccessibility)
            return
        }
        showScrolling(scroll, in: window)
        scroll.start(displayID: displayID)
    }

    func showScrolling(_ scroll: ScrollShotSession, in window: QuickShotWindow) {
        scrolling = scroll
        scroll.onCancel = { [weak self, weak scroll] in
            guard let self, let scroll, scrolling === scroll else { return }
            close(restoreFocus: true)
        }
        scroll.onRestoreSelection = { [weak self, weak scroll, weak window] in
            guard let self, let scroll, let window, scrolling === scroll else { return }
            scroll.close()
            scrolling = nil
            windows.forEach { $0.restoreCanvas() }
            window.focusCanvas()
            updatePointer(at: NSEvent.mouseLocation)
        }
        scroll.onFinish = { [weak self, weak scroll, weak window] image, output in
            guard let self, let scroll, let window, scrolling === scroll else { return }
            finishScrolling(scroll, image: image, output: output, in: window)
        }

        magnifier.stop()
        for panel in windows { panel.showScrollOverlay(panel === window ? scroll.view : nil) }
        scroll.showControls(over: window)
        window.makeKey()
        window.makeFirstResponder(scroll.view)
    }

    private func finishScrolling(_ scroll: ScrollShotSession, image: CGImage, output: QuickShotOutput,
                                 in window: QuickShotWindow) {
        scroll.close()
        scrolling = nil
        windows.filter { $0 !== window }.forEach(dismiss)
        windows = [window]
        annotation.tool = nil
        let scale = scroll.source.width / scroll.region.width
        let bitmap = ShotBitmap(image: image, displaySize: CGSize(width: CGFloat(image.width) * scale,
                                                                 height: CGFloat(image.height) * scale))
        window.showScrollResult(bitmap, region: scroll.region, model: model, annotation: annotation)
        window.focusCanvas()
        if let crop = window.canvas.selectedCrop {
            delivery.perform(output, crop: crop, in: window)
        }
    }
}
