import CoreGraphics

enum ScrollShotWheel {
    static func delivery(for event: CGEvent, in region: CGRect, targets: [WindowServer.Window])
        -> (pid: pid_t, event: CGEvent)? {
        let point = event.location
        guard region.contains(point), let target = target(at: point, in: targets),
              let copy = event.copy() else { return nil }

        copy.setIntegerValueField(.scrollWheelEventDeltaAxis2, value: 0)
        copy.setIntegerValueField(.scrollWheelEventFixedPtDeltaAxis2, value: 0)
        copy.setIntegerValueField(.scrollWheelEventPointDeltaAxis2, value: 0)
        copy.setIntegerValueField(.scrollWheelEventDeltaAxis3, value: 0)
        copy.setIntegerValueField(.scrollWheelEventFixedPtDeltaAxis3, value: 0)
        copy.setIntegerValueField(.scrollWheelEventPointDeltaAxis3, value: 0)
        return (target.pid, copy)
    }

    static func target(at point: CGPoint, in targets: [WindowServer.Window]) -> WindowServer.Window? {
        targets.first { $0.bounds.contains(point) }
    }

    static func automatic(delta: Int, at point: CGPoint) -> CGEvent? {
        guard delta > 0,
              let event = CGEvent(scrollWheelEvent2Source: nil, units: .pixel,
                                  wheelCount: 1, wheel1: -Int32(delta), wheel2: 0, wheel3: 0) else { return nil }
        event.location = point
        event.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
        event.setIntegerValueField(.scrollWheelEventScrollPhase, value: 0)
        event.setIntegerValueField(.scrollWheelEventMomentumPhase, value: 0)
        return event
    }
}
