import CoreGraphics

struct ShotRegionGesture {
    enum Outcome: Equatable {
        case region
        case window(CGWindowID)
        case display
        case waiting
    }

    private static let windowDragThreshold: CGFloat = 4

    let extending: Bool
    let start: CGPoint
    private let startTarget: ShotWindowTargets.Target
    private(set) var end: CGPoint
    private var moved = false
    var isDragging: Bool { moved && !extending }

    init(start: CGPoint, target: ShotWindowTargets.Target, extending: Bool = false) {
        self.extending = extending
        self.start = start
        startTarget = target
        end = start
    }

    mutating func update(to point: CGPoint) {
        end = point
        guard !moved else { return }
        moved = startTarget == .desktop && !extending
            ? end != start
            : hypot(end.x - start.x, end.y - start.y) >= Self.windowDragThreshold
    }

    mutating func finish(at point: CGPoint, target: ShotWindowTargets.Target?) -> Outcome {
        update(to: point)
        if moved { return extending ? .waiting : .region }
        guard startTarget == target else { return .waiting }
        switch startTarget {
        case .window(let id): return .window(id)
        case .desktop: return extending ? .waiting : .display
        case .blocked: return .waiting
        }
    }
}
