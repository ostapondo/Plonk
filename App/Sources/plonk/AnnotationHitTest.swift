import Foundation

struct AnnotationHitTest {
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

    func hit(at point: CGPoint, size: CGSize, viewport: CGRect, allowsText: Bool = false,
             drawing: Bool = false) -> Hit? {
        let controls = selected.map { ShapeControls($0, size: size, viewport: viewport) }
        if let selected, let handle = controls?.handle(at: point) { return .handle(selected, handle) }
        if let mark = frontMark(at: point, size: size, viewport: viewport, drawing: drawing) {
            return mark.kind == .text && !allowsText ? nil : .body(mark)
        }
        if let selected, controls?.containsOutline(point) == true { return .outline(selected) }
        return nil
    }

    func frontMark(at point: CGPoint, size: CGSize, viewport: CGRect, drawing: Bool = false) -> Annotation? {
        for layer in [Annotation.RenderLayer.drawing, .mosaic] {
            if let mark = annotations.last(where: {
                $0.kind.renderLayer == layer
                    && ShapeControls.contains(point, in: $0, size: size, viewport: viewport, interior: !drawing)
            }) { return mark }
        }
        return nil
    }

    func text(at point: CGPoint, in image: CGRect, clippedTo clip: CGRect) -> Annotation? {
        guard clip.contains(point) else { return nil }
        return annotations.last { $0.kind == .text && $0.textBounds(in: image).contains(point) }
    }
}
