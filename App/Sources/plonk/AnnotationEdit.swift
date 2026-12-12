import CoreGraphics

struct AnnotationEdit {
    let index: Int
    let target: ShapeControls.Target
    let start: CGPoint
    let viewport: CGRect

    func preview(_ original: Annotation, to point: CGPoint, shift: Bool) -> Annotation {
        var delta = CGPoint(x: point.x - start.x, y: point.y - start.y)
        var mark = original
        if let patch = original.mosaic {
            let size = viewport.size
            delta.x = (delta.x * size.width).rounded() / size.width
            delta.y = (delta.y * size.height).rounded() / size.height
            let rect = patch.rect
            mark.points = [rect.origin, CGPoint(x: rect.maxX, y: rect.maxY)].map { ImageFit.unitPoint($0, in: viewport) }
        }
        guard delta != .zero else { return original }
        switch target {
        case .move:
            mark.points = mark.points.map { CGPoint(x: $0.x + delta.x, y: $0.y + delta.y) }
        case .endpoint(let index):
            mark.points[index].x += delta.x
            mark.points[index].y += delta.y
        case .resize(let handle):
            let rect = mark.boundingRect(in: CGSize(width: 1, height: 1))
            let change = resize(rect, by: delta, handle: handle, shift: shift)
            guard change != .zero else { return original }
            let first = mark.points[0], last = mark.points[1]
            let xIndex = (first.x < last.x) == (handle.x < 0) ? 0 : 1
            let yIndex = (first.y < last.y) == (handle.y < 0) ? 0 : 1
            mark.points[xIndex].x += change.x
            mark.points[yIndex].y += change.y
        }
        return mark
    }

    private func resize(_ rect: CGRect, by delta: CGPoint, handle: CGPoint, shift: Bool) -> CGPoint {
        let dx = delta.x * handle.x
        let dy = delta.y * handle.y
        let minWidth = 1 / viewport.width
        let minHeight = 1 / viewport.height
        if shift, handle.x != 0, handle.y != 0, !rect.isEmpty {
            let scaleX = dx / rect.width
            let scaleY = dy / rect.height
            let scale = max(abs(scaleX) >= abs(scaleY) ? scaleX : scaleY,
                            minWidth / rect.width - 1, minHeight / rect.height - 1)
            return CGPoint(x: handle.x * rect.width * scale, y: handle.y * rect.height * scale)
        }
        return CGPoint(x: handle.x * max(dx, minWidth - rect.width),
                       y: handle.y * max(dy, minHeight - rect.height))
    }
}
