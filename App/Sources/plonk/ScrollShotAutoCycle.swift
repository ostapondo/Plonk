import CoreMedia

struct ScrollShotAutoCycle {
    enum Observation: Equatable {
        case batch(points: Int)
        case retry

        var points: Int {
            if case .batch(let points) = self { return points }
            return 0
        }
    }

    private enum Step {
        case sending
        case waiting(Observation, after: UInt64, deadline: UInt64)
        case matching(Observation)
    }

    static let ticksPerSecond = 60
    static let settleTime = CMClockConvertHostTimeToSystemUnits(CMTime(value: 1, timescale: 15))
    static let retryInterval = CMClockConvertHostTimeToSystemUnits(CMTime(value: 1, timescale: 5))
    static let frameTimeout = CMClockConvertHostTimeToSystemUnits(CMTime(value: 2, timescale: 1))

    private let pointsPerTick: Double
    private let batchSize: Int
    private var step = Step.sending
    private var fractionalPoints = 0.0
    private var postedPoints = 0

    init(height: CGFloat) {
        let speed = min(480, max(80, Double(height) * 0.6))
        pointsPerTick = speed / Double(Self.ticksPerSecond)
        batchSize = max(1, Int(min(speed / 5, Double(height) * 0.35).rounded(.down)))
    }

    mutating func nextDelta() -> Int {
        guard case .sending = step else { return 0 }
        fractionalPoints += pointsPerTick
        let points = Int(fractionalPoints)
        fractionalPoints -= Double(points)
        return min(points, batchSize - postedPoints)
    }

    @discardableResult
    mutating func didPost(_ points: Int, at time: UInt64) -> Int? {
        postedPoints += points
        guard postedPoints == batchSize else { return nil }
        step = .waiting(.batch(points: postedPoints), after: time + Self.settleTime,
                        deadline: time + Self.frameTimeout)
        return postedPoints
    }

    mutating func observe(displayTime: UInt64) -> Observation? {
        guard case .waiting(let observation, let after, _) = step, displayTime > after else { return nil }
        step = .matching(observation)
        return observation
    }

    mutating func resume(at time: UInt64) {
        switch step {
        case .sending:
            break
        case .waiting(let observation, _, _), .matching(let observation):
            step = .waiting(observation, after: time + Self.settleTime, deadline: time + Self.frameTimeout)
        }
    }

    mutating func resolve(retry: Bool, displayTime: UInt64, now: UInt64) {
        postedPoints = 0
        if retry {
            step = .waiting(.retry, after: displayTime + Self.retryInterval, deadline: now + Self.frameTimeout)
        } else {
            step = .sending
        }
    }

    func hasTimedOut(at time: UInt64) -> Bool {
        if case .waiting(_, _, let deadline) = step { return time >= deadline }
        return false
    }
}
