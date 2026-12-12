import CoreGraphics

struct PinnedShotZoom {
    private var remaining: CGFloat = 0

    mutating func apply(_ change: CGFloat, at current: Int, limits: ClosedRange<Int>) -> Int {
        remaining += change
        let steps = Int(remaining / 10)
        let target = current + steps * 10
        if (current < 100 && target >= 100 || current > 100 && target <= 100) && limits.contains(100) {
            remaining = 0
            return 100
        }
        let percent = target.clamped(to: limits)
        remaining -= CGFloat(steps * 10)
        if percent == limits.lowerBound && remaining < 0 || percent == limits.upperBound && remaining > 0 {
            remaining = 0
        }
        return percent
    }
}
