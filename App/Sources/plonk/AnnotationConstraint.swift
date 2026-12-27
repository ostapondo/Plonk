import CoreGraphics

enum AnnotationConstraint {
    case square
    case lineAngle

    func endpoint(from start: CGPoint, to point: CGPoint, in imageSize: CGSize) -> CGPoint {
        guard imageSize.width > 0, imageSize.height > 0 else { return point }
        // A unit of x and a unit of y cover different distances on a non-square image.
        let dx = (point.x - start.x) * imageSize.width
        let dy = (point.y - start.y) * imageSize.height
        let delta: CGPoint
        switch self {
        case .square:
            let side = max(abs(dx), abs(dy))
            delta = CGPoint(x: dx < 0 ? -side : side, y: dy < 0 ? -side : side)
        case .lineAngle:
            let step: CGFloat = .pi / 12
            let steps = atan2(dy, dx) / step
            // Converting unit coordinates can put an exact midpoint just below the rounding boundary.
            let rounded = (abs(steps) + 1e-12).rounded()
            let angle = (steps < 0 ? -rounded : rounded) * step
            let length = hypot(dx, dy)
            delta = CGPoint(x: length * cos(angle), y: length * sin(angle))
        }
        return CGPoint(
            x: start.x + delta.x / imageSize.width,
            y: start.y + delta.y / imageSize.height)
    }
}
