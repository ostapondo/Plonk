import CoreGraphics
import Darwin

@MainActor
final class ScrollShotEndProbe {
    private var point: CGPoint?
    private var invalidatedAt: UInt64 = 0
    private var lastRequest: UInt64 = 0
    private var checking = false
    private var state = ScrollShotEndState()

    func track(_ point: CGPoint?) {
        self.point = point
        invalidate()
    }

    func manualScroll(_ event: CGEvent) {
        let point = event.location
        if self.point != point || event.getDoubleValueField(.scrollWheelEventPointDeltaAxis1) > 0
            || event.getIntegerValueField(.scrollWheelEventDeltaAxis1) > 0
        {
            track(point)
        }
    }

    func evaluate(
        _ update: ScrollShotStitcher.Update, observation: ScrollShotAutoCycle.Observation?,
        displayTime: UInt64
    ) -> ScrollShotEndState.Decision {
        guard let point else { return .pending }
        guard update == .unchanged else {
            invalidate()
            return .pending
        }

        let decision = state.observe(observation, at: displayTime)
        switch decision {
        case .bottom:
            guard WindowServer.screenshotWindows().first(where: { $0.bounds.contains(point) })?.id == state.bottomWindow
            else {
                invalidate()
                return .pending
            }
        case .stalled:
            track(nil)
        case .pending:
            if !checking, displayTime > max(invalidatedAt, lastRequest) + ScrollShotAutoCycle.retryInterval {
                requestPosition(at: point)
            }
        }
        return decision
    }

    private func requestPosition(at point: CGPoint) {
        checking = true
        let revision = invalidatedAt
        Task { [weak self] in
            let reading = await Task.detached(priority: .userInitiated) {
                () -> (window: CGWindowID, position: VerticalScrollPosition?)? in
                guard let window = WindowServer.screenshotWindows().first(where: { $0.bounds.contains(point) }) else {
                    return nil
                }
                return (window.id, WindowManager.verticalScrollPosition(at: point, pid: window.pid))
            }.value
            guard let self else { return }
            checking = false
            guard invalidatedAt == revision else { return }
            lastRequest = mach_absolute_time()
            state.record(reading?.position, window: reading?.window, at: lastRequest)
        }
    }

    func invalidate() {
        invalidatedAt = mach_absolute_time()
        state = ScrollShotEndState()
    }
}
