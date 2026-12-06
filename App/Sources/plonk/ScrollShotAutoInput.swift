import CoreGraphics

struct ScrollShotAutoInput {
    static let ticksPerSecond = 60

    private let pointsPerTick: Double
    private let limit: Int
    private var fractionalPoints = 0.0
    private var pending = 0
    private var deliveries: [(time: UInt64, points: Int)] = []

    init(height: CGFloat) {
        pointsPerTick = min(480, max(80, Double(height) * 0.6)) / Double(Self.ticksPerSecond)
        limit = Int((height * 0.35).rounded(.down))
    }

    mutating func nextDelta() -> Int {
        guard pending < limit else { return 0 }
        fractionalPoints += pointsPerTick
        let points = Int(fractionalPoints.rounded(.toNearestOrEven))
        fractionalPoints -= Double(points)
        return min(points, limit - pending)
    }

    mutating func record(_ points: Int, at time: UInt64) {
        guard points > 0 else { return }
        pending += points
        deliveries.append((time, points))
    }

    /// The frame can only confirm events already posted at its display time.
    mutating func confirm(through frameTime: UInt64) -> Bool {
        let count = deliveries.firstIndex { $0.time > frameTime } ?? deliveries.endIndex
        guard count > 0 else { return false }
        pending -= deliveries.prefix(count).reduce(0) { $0 + $1.points }
        deliveries.removeFirst(count)
        return true
    }
}
