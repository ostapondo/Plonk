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

    static let ticksPerSecond = 60
    static let settleTime = CMClockConvertHostTimeToSystemUnits(CMTime(value: 1, timescale: 15))
    static let sampleInterval = CMClockConvertHostTimeToSystemUnits(CMTime(value: 1, timescale: 5))
    static let retryInterval = CMClockConvertHostTimeToSystemUnits(CMTime(value: 1, timescale: 5))
    static let frameTimeout = CMClockConvertHostTimeToSystemUnits(CMTime(value: 2, timescale: 1))

    private let pointsPerTick: Double
    private let travelLimit: Int
    private var fractionalPoints = 0.0
    private var pending: [(points: Int, time: UInt64)] = []
    private var pendingPoints = 0
    private var nextFrameAt: UInt64
    private var deadline: UInt64
    private var matching = false
    private var retrying = false

    init(height: CGFloat, now: UInt64) {
        let limit = max(1, Int(Double(height) * 0.35))
        let speed = min(480, max(80, Double(height) * 0.6), Double(limit) / 0.4)
        pointsPerTick = speed / Double(Self.ticksPerSecond)
        travelLimit = limit
        nextFrameAt = now + Self.sampleInterval
        deadline = now + Self.frameTimeout
    }

    mutating func nextDelta() -> Int {
        guard !retrying, pendingPoints < travelLimit else { return 0 }
        fractionalPoints += pointsPerTick
        let points = Int(fractionalPoints)
        fractionalPoints -= Double(points)
        return min(points, travelLimit - pendingPoints)
    }

    mutating func didPost(_ points: Int, at time: UInt64) {
        pending.append((points, time))
        pendingPoints += points
    }

    mutating func observe(displayTime: UInt64) -> Observation? {
        guard !matching, displayTime >= nextFrameAt else { return nil }
        matching = true
        if retrying { return .retry }
        let points = settledInput(at: displayTime).reduce(0) { $0 + $1.points }
        return .batch(points: points)
    }

    mutating func resume(at time: UInt64) {
        matching = false
        nextFrameAt = time + Self.settleTime
        deadline = time + Self.frameTimeout
    }

    mutating func resolve(retry: Bool, displayTime: UInt64, now: UInt64) {
        matching = false
        retrying = retry
        deadline = now + Self.frameTimeout
        if retry {
            nextFrameAt = now + Self.retryInterval
            return
        }
        nextFrameAt = displayTime + Self.sampleInterval
        let settled = settledInput(at: displayTime)
        pendingPoints -= settled.reduce(0) { $0 + $1.points }
        pending.removeFirst(settled.count)
    }

    func hasTimedOut(at time: UInt64) -> Bool {
        !matching && time >= deadline
    }

    private func settledInput(at displayTime: UInt64) -> ArraySlice<(points: Int, time: UInt64)> {
        pending.prefix { $0.time + Self.settleTime < displayTime }
    }
}
