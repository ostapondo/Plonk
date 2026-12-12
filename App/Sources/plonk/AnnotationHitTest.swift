import SwiftUI

extension AnnotationHistory {
    func frontMark(at point: CGPoint, in image: CGRect, clippedTo clip: CGRect,
                   pixelViewport: CGRect? = nil) -> Annotation? {
        guard clip.contains(point) else { return nil }
        let local = CGPoint(x: point.x - image.minX, y: point.y - image.minY)
        for layer in Annotation.RenderLayer.allCases.reversed() {
            if let hit = annotations.reversed().first(where: {
                $0.kind.renderLayer == layer && $0.contains(local, in: image.size, pixelViewport: pixelViewport)
            }) { return hit }
        }
        return nil
    }
}

extension Annotation {
    fileprivate func contains(_ point: CGPoint, in size: CGSize, pixelViewport: CGRect?) -> Bool {
        let image = CGRect(origin: .zero, size: size)
        let path: Path
        switch kind {
        case .stepNumber:
            return stepBadge(in: image)?.path.contains(point) == true
        case .text:
            return textBounds(in: image).contains(point)
        case .mosaic:
            guard let pixelViewport, let mosaic else { return false }
            let unit = ImageFit.unitPoint(point, in: image)
            return mosaic.rect.contains(CGPoint(x: pixelViewport.minX + unit.x * pixelViewport.width,
                                                y: pixelViewport.minY + unit.y * pixelViewport.height))
        case .line, .arrow:
            path = AnnotationRenderer.linePath(for: self, in: size)
        case .rectangle, .regionHighlight:
            path = Path(boundingRect(in: size))
        case .ellipse:
            path = Path(ellipseIn: boundingRect(in: size))
        case .pen, .highlight:
            path = Path { path in
                path.addLines(points.map { CGPoint(x: $0.x * size.width, y: $0.y * size.height) })
            }
        }
        let stroke = StrokeStyle(lineWidth: width * size.width, lineCap: .round, lineJoin: .round)
        return path.strokedPath(stroke).contains(point)
    }
}
