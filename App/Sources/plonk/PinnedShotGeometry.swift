import CoreGraphics

struct PinnedShotGeometry {
    struct Anchor {
        let x: CGFloat
        let y: CGFloat

        static let topLeft = Self(x: 0, y: 1)
        static let center = Self(x: 0.5, y: 0.5)

        init(x: CGFloat, y: CGFloat) {
            self.x = x
            self.y = y
        }

        init(pointer: CGPoint, in frame: CGRect) {
            self.init(x: ((pointer.x - frame.minX) / frame.width).clamped(to: 0...1),
                      y: ((pointer.y - frame.minY) / frame.height).clamped(to: 0...1))
        }
    }

    struct Placement {
        let frame: CGRect
        let percent: Int
    }

    let originalSize: CGSize
    let workArea: CGRect

    var limits: ClosedRange<Int> {
        let fit = min(workArea.width / originalSize.width, workArea.height / originalSize.height)
        let maximum = Int((fit * 10).rounded(.down)) * 10
        // A pin moved from a large display to a very small one may need a scale below 10%.
        guard maximum >= 10 else {
            let fallback = max(1, Int((fit * 100).rounded(.down)))
            return fallback...fallback
        }
        let shortSide = min(originalSize.width, originalSize.height)
        let minimum = Int((120 / shortSide).rounded(.up)) * 10
        return min(maximum, minimum)...maximum
    }

    func place(_ percent: Int, at point: CGPoint, anchor: Anchor) -> Placement {
        let percent = percent.clamped(to: limits)
        let fit = min(workArea.width / originalSize.width, workArea.height / originalSize.height)
        let scale = min(CGFloat(percent) / 100, fit)
        let size = CGSize(width: originalSize.width * scale, height: originalSize.height * scale)
        let maxX = max(workArea.minX, workArea.maxX - size.width)
        let maxY = max(workArea.minY, workArea.maxY - size.height)
        let origin = CGPoint(x: (point.x - size.width * anchor.x).clamped(to: workArea.minX...maxX),
                             y: (point.y - size.height * anchor.y).clamped(to: workArea.minY...maxY))
        return Placement(frame: CGRect(origin: origin, size: size), percent: percent)
    }

    func resizePercent(from startingPercent: Int, current: Int, draggedBy delta: CGPoint) -> Int {
        let w = originalSize.width
        let h = originalSize.height
        let change = (delta.x * w - delta.y * h) / (w * w + h * h) * 100
        let target = CGFloat(startingPercent) + change
        return current + Int((target - CGFloat(current)) / 10) * 10
    }

    static func showsControls(size: CGSize) -> Bool { size.width >= 70 && size.height >= 70 }

    // The detached row touches the image, keeping a continuous path for the pointer.
    static func controlRow(around frame: CGRect, in area: CGRect, size: CGSize) -> CGRect? {
        let above = area.maxY - frame.maxY
        let below = frame.minY - area.minY
        let nearHorizontalEdge = min(frame.minX - area.minX, area.maxX - frame.maxX) < 6
        guard min(above, below) < 6 || nearHorizontalEdge else { return nil }
        let y: CGFloat
        if above >= below, above >= size.height {
            y = frame.maxY
        } else if below >= size.height {
            y = frame.minY - size.height
        } else {
            return nil
        }
        let width = min(size.width, area.width)
        let x = (frame.midX - width / 2).clamped(to: area.minX...(area.maxX - width))
        return CGRect(x: x, y: y, width: width, height: size.height)
    }
}
