import CoreGraphics

struct AnnotationViewport {
    let imageFrame: CGRect
    let clip: CGRect
    let pixelViewport: CGRect

    init(image: CGRect, clip: CGRect? = nil, pixels: CGRect) {
        imageFrame = image
        self.clip = clip ?? image
        pixelViewport = pixels
    }

    func localPoint(_ point: CGPoint) -> CGPoint? {
        guard clip.contains(point) else { return nil }
        return CGPoint(x: point.x - imageFrame.minX, y: point.y - imageFrame.minY)
    }

    func unitPoint(_ point: CGPoint) -> CGPoint {
        ImageFit.unitPoint(point, in: imageFrame)
    }

    var unitClip: CGRect {
        CGRect(spanning: unitPoint(clip.origin), unitPoint(CGPoint(x: clip.maxX, y: clip.maxY)))
    }

    func viewRect(for pixels: CGRect) -> CGRect {
        let origin = ImageFit.unitPoint(pixels.origin, in: pixelViewport)
        return CGRect(x: imageFrame.minX + origin.x * imageFrame.width,
                      y: imageFrame.minY + origin.y * imageFrame.height,
                      width: pixels.width / pixelViewport.width * imageFrame.width,
                      height: pixels.height / pixelViewport.height * imageFrame.height)
    }

    static func pixelPoint(_ point: CGPoint, in viewport: CGRect) -> CGPoint {
        func snap(_ pixel: CGFloat) -> CGFloat {
            let edge = pixel.rounded()
            return abs(pixel - edge) <= 2 * pixel.ulp ? edge : pixel
        }
        return CGPoint(x: snap(viewport.minX + point.x * viewport.width),
                       y: snap(viewport.minY + point.y * viewport.height))
    }

    static func referenceWidth(for kind: Annotation.Kind, viewWidth: CGFloat, pixelWidth: CGFloat?) -> CGFloat {
        kind == .regionHighlight ? pixelWidth ?? viewWidth : viewWidth
    }
}
