import SwiftUI

struct ShotMosaic: Equatable {
    let rect: CGRect
    let image: CGImage
    let sampledRect: CGRect

    func frame(in size: CGSize, viewport: CGRect) -> CGRect {
        frame(for: rect, in: size, viewport: viewport)
    }

    private func frame(for rect: CGRect, in size: CGSize, viewport: CGRect) -> CGRect {
        AnnotationViewport(image: CGRect(origin: .zero, size: size), pixels: viewport).viewRect(for: rect)
    }

    func draw(in context: GraphicsContext, size: CGSize, viewport: CGRect) {
        guard sampledRect.intersects(viewport) else { return }
        let frame = frame(for: sampledRect, in: size, viewport: viewport)
        // A transparent sample replaces the base and earlier mosaics inside the patch.
        var patchContext = context
        patchContext.blendMode = .copy
        patchContext.draw(Image(decorative: image, scale: 1).interpolation(.none), in: frame)
    }
}
