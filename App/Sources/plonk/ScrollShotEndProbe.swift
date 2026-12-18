import CoreGraphics
import Darwin

@MainActor
final class ScrollShotEndProbe {
    private var point: CGPoint?
    private var invalidatedAt: UInt64 = 0
    private var lastRequest: UInt64 = 0
    private var checking = false
    private var bottom: (window: CGWindowID, time: UInt64, confirmed: Bool)?

    func track(_ point: CGPoint?) {
        self.point = point
        invalidate()
    }

    func manualScroll(_ event: CGEvent) {
        let point = event.location
        if self.point != point || event.getDoubleValueField(.scrollWheelEventPointDeltaAxis1) > 0
            || event.getIntegerValueField(.scrollWheelEventDeltaAxis1) > 0 {
            track(point)
        }
    }

    func reachedBottom(after update: ScrollShotStitcher.Update, displayTime: UInt64) -> Bool {
        guard let point else { return false }
        guard update == .unchanged else {
            invalidate()
            return false
        }

        // Require the pixels to remain unchanged after the second scrollbar reading.
        let interval = ScrollShotAutoCycle.retryInterval
        if let bottom, bottom.confirmed, displayTime > bottom.time + interval {
            if WindowServer.screenshotWindows().first(where: { $0.bounds.contains(point) })?.id == bottom.window {
                return true
            }
            invalidate()
        }
        guard !checking, displayTime > max(invalidatedAt, lastRequest) + interval else { return false }
        checking = true
        let revision = invalidatedAt
        Task { [weak self] in
            let window = await Task.detached(priority: .userInitiated) { () -> CGWindowID? in
                guard let window = WindowServer.screenshotWindows().first(where: { $0.bounds.contains(point) }),
                      WindowManager.scrollableContentIsAtBottom(at: point, pid: window.pid) else { return nil }
                return window.id
            }.value
            guard let self else { return }
            checking = false
            guard invalidatedAt == revision else { return }
            lastRequest = mach_absolute_time()
            bottom = window.map { ($0, self.lastRequest, self.bottom?.window == $0) }
        }
        return false
    }

    func invalidate() {
        invalidatedAt = mach_absolute_time()
        bottom = nil
    }
}
