import CoreGraphics

enum ShotStepGesture {
    case place(CGPoint, color: AnnotationColor, diameter: Int, captureWidth: CGFloat)
    case move(Annotation, from: CGPoint)

    func movedMark(to point: CGPoint, image: CGRect, clip: CGRect) -> Annotation? {
        guard case .move(var mark, let start) = self, let anchor = mark.points.first else { return nil }
        let dx = point.x - start.x
        let dy = point.y - start.y
        guard hypot(dx, dy) >= 1 else { return mark }
        let lower = ImageFit.unitPoint(clip.origin, in: image)
        let upper = ImageFit.unitPoint(CGPoint(x: clip.maxX, y: clip.maxY), in: image)
        mark.points = [CGPoint(x: (anchor.x + dx / image.width).clamped(to: lower.x...upper.x),
                               y: (anchor.y + dy / image.height).clamped(to: lower.y...upper.y))]
        return mark
    }
}
