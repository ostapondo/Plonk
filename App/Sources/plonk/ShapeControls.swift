import SwiftUI

struct ShapeControls {
    enum Target {
        case move
        case endpoint(Int)
        case resize(CGPoint)

        func cursor(dragging: Bool = false) -> NSCursor {
            switch self {
            case .move, .endpoint: return dragging ? .closedHand : .openHand
            case .resize(let direction): return QuickShotResizeCursor.forHandle(direction)
            }
        }
    }

    struct Selection {
        let id: UUID
        let color: Color
    }

    private static let radius: CGFloat = 5
    private static let border: CGFloat = 2
    private static let outlineStyle = StrokeStyle(lineWidth: 1, dash: [3, 2])
    private static let edgeReach: CGFloat = 6
    let outline: CGRect?
    let handles: [(target: Target, center: CGPoint)]
    private var outlinePath: Path? { outline.map { Path(roundedRect: $0, cornerRadius: 2) } }

    init(_ mark: Annotation, size: CGSize, viewport: CGRect) {
        switch mark.kind {
        case .line, .arrow:
            outline = nil
            handles = mark.points.enumerated().map { index, point in
                (.endpoint(index), CGPoint(x: point.x * size.width, y: point.y * size.height))
            }
        case .pen, .highlight:
            let stroke = AnnotationRenderer.stroke(for: mark, in: size)
            outline = stroke.path.strokedPath(stroke.style).boundingRect
            handles = []
        case .rectangle, .ellipse, .regionHighlight, .mosaic:
            let rect = mark.mosaic?.frame(in: size, viewport: viewport) ?? mark.boundingRect(in: size)
            outline = rect
            handles = [-1, 0, 1].flatMap { y in
                [-1, 0, 1].compactMap { x in
                    guard x != 0 || y != 0 else { return nil }
                    let direction = CGPoint(x: x, y: y)
                    let center = CGPoint(x: rect.midX + direction.x * rect.width / 2,
                                         y: rect.midY + direction.y * rect.height / 2)
                    return (.resize(direction), center)
                }
            }
        case .text, .stepNumber:
            outline = nil
            handles = []
        }
    }

    func handle(at point: CGPoint) -> Target? {
        func distance(_ center: CGPoint) -> CGFloat { hypot(center.x - point.x, center.y - point.y) }
        guard let closest = handles.min(by: { distance($0.center) < distance($1.center) }),
              distance(closest.center) <= Self.radius + Self.border / 2 else { return nil }
        return closest.target
    }

    func containsOutline(_ point: CGPoint) -> Bool {
        guard let outlinePath else { return false }
        let style = Self.outlineStyle
        let dashes = outlinePath.cgPath.copy(dashingWithPhase: style.dashPhase, lengths: style.dash)
        return Path(dashes).strokedPath(StrokeStyle(lineWidth: style.lineWidth)).contains(point)
    }

    /// With `interior` false an area mark counts only near its edge, so a drawing tool can start inside it.
    static func contains(_ point: CGPoint, in mark: Annotation, size: CGSize, viewport: CGRect,
                         interior: Bool = true) -> Bool {
        func covers(_ frame: CGRect) -> Bool {
            interior ? frame.contains(point) : frame.insetBy(dx: -edgeReach, dy: -edgeReach).contains(point)
                && !frame.insetBy(dx: edgeReach, dy: edgeReach).contains(point)
        }
        switch mark.kind {
        case .mosaic:
            return mark.mosaic.map { covers($0.frame(in: size, viewport: viewport)) } == true
        case .text:
            return mark.textBounds(in: CGRect(origin: .zero, size: size)).contains(point)
        case .stepNumber:
            return mark.stepBadge(in: CGRect(origin: .zero, size: size))?.path.contains(point) == true
        case .regionHighlight where covers(mark.boundingRect(in: size)):
            return true
        default:
            let stroke = AnnotationRenderer.stroke(for: mark, in: size)
            return stroke.path.strokedPath(stroke.style).contains(point)
        }
    }

    func draw(in context: GraphicsContext, color: Color) {
        if let outlinePath {
            context.stroke(outlinePath, with: .color(color), style: Self.outlineStyle)
        }
        for handle in handles {
            let rect = CGRect(origin: handle.center, size: .zero).insetBy(dx: -Self.radius, dy: -Self.radius)
            let dot = Path(ellipseIn: rect)
            context.fill(dot, with: .color(.white))
            context.stroke(dot, with: .color(color), lineWidth: Self.border)
        }
    }
}
