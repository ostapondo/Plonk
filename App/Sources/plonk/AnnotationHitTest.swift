import SwiftUI

struct AnnotationHitTest {
    private enum Coverage {
        case artwork
        case tolerance
    }

    enum Hit {
        case handle(Annotation, ShapeControls.Target)
        case body(Annotation)
        case outline(Annotation)

        var mark: Annotation {
            switch self {
            case .handle(let mark, _), .body(let mark), .outline(let mark): mark
            }
        }

        var target: ShapeControls.Target {
            if case .handle(_, let target) = self { return target }
            return .move
        }
    }

    let annotations: [Annotation]
    let selected: Annotation?

    func hit(
        at point: CGPoint, size: CGSize, viewport: CGRect, allowsText: Bool = false,
        drawing: Bool = false
    ) -> Hit? {
        let controls = selected.map { ShapeControls($0, size: size, viewport: viewport) }
        if let selected, let handle = controls?.handle(at: point) { return .handle(selected, handle) }
        if let mark = frontMark(at: point, size: size, viewport: viewport, drawing: drawing) {
            return mark.kind == .text && !allowsText ? nil : .body(mark)
        }
        if let selected, controls?.containsOutline(point) == true { return .outline(selected) }
        return nil
    }

    func frontMark(at point: CGPoint, size: CGSize, viewport: CGRect, drawing: Bool = false) -> Annotation? {
        var frontTolerance: Annotation?
        for layer in [Annotation.RenderLayer.drawing, .mosaic] {
            for mark in annotations.reversed() where mark.kind.renderLayer == layer {
                switch coverage(at: point, in: mark, size: size, viewport: viewport, drawing: drawing) {
                case .artwork: return mark
                case .tolerance: if frontTolerance == nil { frontTolerance = mark }
                case nil: break
                }
            }
        }
        return frontTolerance
    }

    private func coverage(
        at point: CGPoint, in mark: Annotation, size: CGSize, viewport: CGRect,
        drawing: Bool
    ) -> Coverage? {
        switch mark.kind {
        case .mosaic:
            guard let frame = mark.mosaic?.frame(in: size, viewport: viewport) else { return nil }
            return areaCoverage(at: point, in: frame, drawing: drawing)
        case .text:
            return mark.textBounds(in: CGRect(origin: .zero, size: size)).contains(point) ? .artwork : nil
        case .stepNumber:
            let badge = mark.stepBadge(in: CGRect(origin: .zero, size: size))
            return badge?.path.contains(point) == true ? .artwork : nil
        default: break
        }

        let stroke = AnnotationRenderer.stroke(for: mark, in: size)
        let path = stroke.path.cgPath
        let style = stroke.style
        let bounds = path.boundingBox
        func containsStroke(width: CGFloat) -> Bool {
            let reach = width / 2
            guard width > 0, point.x >= bounds.minX - reach, point.x <= bounds.maxX + reach,
                point.y >= bounds.minY - reach, point.y <= bounds.maxY + reach
            else { return false }
            return path.copy(
                strokingWithWidth: width, lineCap: style.lineCap, lineJoin: style.lineJoin,
                miterLimit: style.miterLimit
            ).contains(point)
        }

        let width = style.lineWidth
        if containsStroke(width: width) { return .artwork }
        if mark.kind == .regionHighlight {
            return areaCoverage(at: point, in: mark.boundingRect(in: size), drawing: drawing)
        }
        return width < 8 && containsStroke(width: 8) ? .tolerance : nil
    }

    private func areaCoverage(at point: CGPoint, in frame: CGRect, drawing: Bool) -> Coverage? {
        let distance = max(frame.minX - point.x, point.x - frame.maxX, frame.minY - point.y, point.y - frame.maxY)
        guard drawing else { return distance <= 0 ? .artwork : nil }
        guard (-6...6).contains(distance) else { return nil }
        return distance <= 0 ? .artwork : .tolerance
    }

    func text(at point: CGPoint, in image: CGRect, clippedTo clip: CGRect) -> Annotation? {
        guard clip.contains(point) else { return nil }
        return annotations.last { $0.kind == .text && $0.textBounds(in: image).contains(point) }
    }
}
