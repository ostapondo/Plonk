import AppKit
import os

// Automatic mode: posts wheel events at the region until the window under it changes.
extension ScrollShotSession {

    func windowNumber(at point: CGPoint) -> Int {
        NSWindow.windowNumber(at: CGSpace.flip(point), belowWindowWithWindowNumber: 0)
    }

    func startAutomatic() {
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

    func automaticTargetLeft() {
        Self.log.debug("stop=targetLeft")
        frameValidAfter = mach_absolute_time()
        endProbe.track(nil)
        progress.targetLeft()
        stopAutomatic()
        view.update(progress)
    }

    func stopAutomatic() {
        automaticTimer?.invalidate()
        automaticTimer = nil
        automaticTarget = nil
        automaticCycle = nil
    }
}
