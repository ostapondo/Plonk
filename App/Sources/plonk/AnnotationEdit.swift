import CoreGraphics

struct AnnotationEdit {
    let target: ShapeControls.Target
    let start: CGPoint
    let viewport: CGRect
    let movementBounds: CGRect?

    func preview(_ original: Annotation, to point: CGPoint, shift: Bool) -> Annotation {
        var delta = CGPoint(x: point.x - start.x, y: point.y - start.y)
        var mark = original
        if let patch = original.mosaic {
            let size = viewport.size
            delta.x = (delta.x * size.width).rounded() / size.width
            delta.y = (delta.y * size.height).rounded() / size.height
            let rect = patch.rect
            mark.points = [rect.origin, CGPoint(x: rect.maxX, y: rect.maxY)].map {
                ImageFit.unitPoint($0, in: viewport)
            }
        }
        guard delta != .zero else { return original }
        switch target {
        case .move:
            mark.points = mark.points.map { point in
                let x = point.x + delta.x
                let y = point.y + delta.y
                guard let bounds = movementBounds else { return CGPoint(x: x, y: y) }
                return CGPoint(x: x.clamped(to: bounds.minX...bounds.maxX), y: y.clamped(to: bounds.minY...bounds.maxY))
            }
        case .endpoint(let index):
            var endpoint = CGPoint(x: mark.points[index].x + delta.x, y: mark.points[index].y + delta.y)
            if shift, let constraint = mark.kind.shiftConstraint {
                endpoint = constraint.endpoint(from: mark.points[1 - index], to: endpoint, in: viewport.size)
            }
            mark.points[index] = endpoint
        case .resize(let handle):
            let rect = mark.boundingRect(in: CGSize(width: 1, height: 1))
            let change = resize(rect, by: delta, handle: handle, shift: shift)
            guard change != .zero else { return original }
            let first = mark.points[0]
            let last = mark.points[1]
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
        let width = rect.width + dx
        let height = rect.height + dy
        var newWidth = max(abs(width), minWidth)
        var newHeight = max(abs(height), minHeight)
        if shift, handle.x != 0, handle.y != 0, !rect.isEmpty {
            let scaleX = dx / rect.width
            let scaleY = dy / rect.height
            let extentScale = abs(scaleX) >= abs(scaleY) ? width / rect.width : height / rect.height
            let scale = max(abs(extentScale), minWidth / rect.width, minHeight / rect.height)
            newWidth = rect.width * scale
            newHeight = rect.height * scale
        }
        let signedWidth = width < 0 ? -newWidth : newWidth
        let signedHeight = height < 0 ? -newHeight : newHeight
        return CGPoint(x: handle.x * (signedWidth - rect.width), y: handle.y * (signedHeight - rect.height))
    }
}
