import CoreGraphics
import CoreMedia

struct ScrollShotEndState {
    enum Decision { case pending, bottom, stalled }

    private static let stallInterval = CMClockConvertHostTimeToSystemUnits(CMTime(value: 3, timescale: 1))
    private var unchangedSince: UInt64?
    private var lastPosition: (window: CGWindowID, value: Double)?
    private var bottom: (window: CGWindowID, time: UInt64, confirmed: Bool)?

    var bottomWindow: CGWindowID? { bottom?.window }

    mutating func record(_ position: VerticalScrollPosition?, window: CGWindowID?, at time: UInt64) {
        guard let window, let position else {
            bottom = nil
            return
        }
        // A solid area can move without changing a single captured pixel.
        if let lastPosition, lastPosition.window != window || lastPosition.value != position.value {
            unchangedSince = nil
        }
        lastPosition = (window, position.value)
        if position.value == position.maximum {
            bottom = (window, time, bottom?.window == window)
        } else {
            bottom = nil
        }
    }

    mutating func observe(_ observation: ScrollShotAutoCycle.Observation?, at time: UInt64) -> Decision {
        // The second reading must be followed by a later stable frame.
        if let bottom, bottom.confirmed, time > bottom.time + ScrollShotAutoCycle.retryInterval {
            return .bottom
        }
        guard let observation, observation.points > 0 else {
            unchangedSince = nil
            return .pending
        }
        if let unchangedSince {
            return time >= unchangedSince + Self.stallInterval ? .stalled : .pending
        }
        unchangedSince = time
        return .pending
    }
}
