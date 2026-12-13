import CoreImage.CIFilterBuiltins

struct ShotMosaicSource {
    private static let context = CIContext()
    private let image: CIImage
    let viewport: CGRect

    init(bitmap: ShotBitmap, viewport: CGRect? = nil) {
        image = CIImage(cgImage: bitmap.image).clampedToExtent()
        imageBounds = CGRect(origin: .zero, size: bitmap.size)
        self.viewport = viewport ?? imageBounds
        colorSpace = bitmap.image.colorSpace.flatMap { $0.model == .rgb ? $0 : nil }
    }

    private let imageBounds: CGRect
    private let colorSpace: CGColorSpace?

    func render(_ mark: Annotation, clippedTo clip: CGRect? = nil) -> ShotMosaic? {
        guard let blockSize = mark.mosaicBlockSize else { return nil }
        let rect = mark.boundingRect(mappingPoints: pixelPoint)
        let editing = mark.mosaic != nil
        let visible = rect.intersection(editing ? imageBounds : clip ?? viewport)
        guard !visible.isEmpty else { return nil }
        let pixels = visible.integral
        return render(rect: editing ? rect.integral : pixels, pixels: pixels, blockSize: blockSize)
    }

    func render(_ patch: ShotMosaic, blockSize: Int) -> ShotMosaic? {
        render(rect: patch.rect, pixels: patch.sampledRect, blockSize: blockSize)
    }

    private func render(rect: CGRect, pixels: CGRect, blockSize: Int) -> ShotMosaic? {
        let filter = CIFilter.pixellate()
        filter.inputImage = image
        filter.scale = Float(blockSize)
        // Core Image grows upward. The block grid starts at the bitmap's top-left.
        filter.center = CGPoint(x: 0, y: imageBounds.height)
        let block = CGFloat(blockSize)
        // Render whole blocks so each sample falls inside the requested extent.
        let tiles = CGRect(spanning: CGPoint(x: floor(pixels.minX / block) * block,
                                             y: floor(pixels.minY / block) * block),
                           CGPoint(x: ceil(pixels.maxX / block) * block,
                                   y: ceil(pixels.maxY / block) * block))
        let extent = CGRect(x: tiles.minX, y: imageBounds.height - tiles.maxY,
                            width: tiles.width, height: tiles.height)
        guard let output = filter.outputImage,
              let grid = Self.context.createCGImage(output, from: extent, format: .RGBA8, colorSpace: colorSpace),
              let patch = grid.cropping(to: pixels.offsetBy(dx: -tiles.minX, dy: -tiles.minY)) else { return nil }
        return ShotMosaic(rect: rect, image: patch, sampledRect: pixels)
    }

    private func pixelPoint(_ point: CGPoint) -> CGPoint {
        // The round trip through unit coordinates can move an exact pixel edge by an ULP.
        func snap(_ pixel: CGFloat) -> CGFloat {
            let edge = pixel.rounded()
            return abs(pixel - edge) <= 2 * pixel.ulp ? edge : pixel
        }
        return CGPoint(x: snap(viewport.minX + point.x * viewport.width),
                       y: snap(viewport.minY + point.y * viewport.height))
    }
}
