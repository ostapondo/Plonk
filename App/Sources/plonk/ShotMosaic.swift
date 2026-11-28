import SwiftUI

struct ShotMosaic: Equatable {
    let rect: CGRect
    let image: CGImage

    func draw(in context: inout GraphicsContext, size: CGSize, viewport: CGRect) {
        guard rect.intersects(viewport) else { return }
        let origin = ImageFit.unitPoint(rect.origin, in: viewport)
        let frame = CGRect(x: origin.x * size.width, y: origin.y * size.height,
                           width: rect.width / viewport.width * size.width,
                           height: rect.height / viewport.height * size.height)
        context.draw(Image(decorative: image, scale: 1).interpolation(.none), in: frame)
    }
}
