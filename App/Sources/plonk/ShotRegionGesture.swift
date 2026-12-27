import CoreGraphics

struct ShotRegionGesture {
    enum Outcome: Equatable {
        case region
        case window(CGWindowID)
        case display
        case waiting
    }

    private static let windowDragThreshold: CGFloat = 4

    private let allowsRegion: Bool
    let extending: Bool
    let start: CGPoint
    private let startTarget: ShotWindowTargets.Target
    private(set) var end: CGPoint
    private var moved = false
    var isDragging: Bool { moved && allowsRegion && !extending }

    init(start: CGPoint, target: ShotWindowTargets.Target, allowsRegion: Bool = true, extending: Bool = false) {
        self.allowsRegion = allowsRegion
        self.extending = extending
        self.start = start
        startTarget = target
        end = start
    }

    mutating func update(to point: CGPoint) {
        end = point
        guard !moved else { return }
        moved =
            startTarget == .desktop && !extending
            ? end != start
            : hypot(end.x - start.x, end.y - start.y) >= Self.windowDragThreshold
    }

    mutating func finish(at point: CGPoint, target: ShotWindowTargets.Target?) -> Outcome {
        update(to: point)
        if moved { return isDragging ? .region : .waiting }
        guard startTarget == target else { return .waiting }
        switch startTarget {
        case .window(let id): return .window(id)
        case .desktop: return allowsRegion && !extending ? .display : .waiting
        case .blocked: return .waiting
        }
    }
}
