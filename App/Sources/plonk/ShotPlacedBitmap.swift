import AppKit

struct ShotPlacedBitmap {
    let bitmap: ShotBitmap
    let frame: CGRect

    // Global CG coordinates. The shadow bitmap can extend beyond the window frame.
    static func layer(_ bitmap: ShotBitmap, windowBounds: CGRect) -> Self {
        let frame = alignedFrame(
            pixels: bitmap.size, content: opaqueBounds(of: bitmap.image),
            nominalSize: bitmap.displaySize, window: windowBounds)
        return Self(bitmap: bitmap, frame: frame)
    }

    private static func alignedFrame(pixels: CGSize, content: CGRect?, nominalSize: CGSize, window: CGRect) -> CGRect {
        let maximumScale = min(pixels.width / window.width, pixels.height / window.height)
        let nominalScale = min(maximumScale, pixels.width / max(nominalSize.width, 1))
        if let content {
            let xScale = content.width / window.width
            let yScale = content.height / window.height
            let scale = ((xScale + yScale) / 2).rounded()
            // Translucent windows may have opaque areas that do not describe the frame.
            if scale >= 0.95, scale <= maximumScale, abs(xScale - scale) < 0.03, abs(yScale - scale) < 0.03 {
                return CGRect(
                    x: window.minX - content.minX / scale, y: window.minY - content.minY / scale,
                    width: pixels.width / scale, height: pixels.height / scale)
            }
        }
        let size = CGSize(width: pixels.width / nominalScale, height: pixels.height / nominalScale)
        return CGRect(
            x: window.midX - size.width / 2, y: window.midY - size.height / 2,
            width: size.width, height: size.height)
    }

    static func composite(_ backToFront: [Self]) -> Self? {
        guard let first = backToFront.first else { return nil }
        if backToFront.count == 1 {
            guard let opaque = ShotBitmap(capture: first.bitmap.compositedOnWhite(), displaySize: first.frame.size)
            else { return nil }
            return Self(bitmap: opaque, frame: first.frame)
        }
        let frame = backToFront.dropFirst().reduce(first.frame) { $0.union($1.frame) }
        let scale = backToFront.map { $0.bitmap.size.width / $0.frame.width }.max() ?? 1
        guard
            let context = ShotBitmap.whiteBackgroundContext(
                width: Int(ceil(frame.width * scale)),
                height: Int(ceil(frame.height * scale)))
        else { return nil }
        for layer in backToFront {
            let rect = CGRect(
                x: (layer.frame.minX - frame.minX) * scale, y: (frame.maxY - layer.frame.maxY) * scale,
                width: layer.frame.width * scale, height: layer.frame.height * scale)
            context.draw(layer.bitmap.image, in: rect)
        }
        guard let image = context.makeImage() else { return nil }
        return Self(bitmap: ShotBitmap(image: image, displaySize: frame.size), frame: frame)
    }

    private static func opaqueBounds(of image: CGImage) -> CGRect? {
        let width = image.width
        let height = image.height
        let layout = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
        guard
            let alpha = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: layout),
            let data = alpha.data?.assumingMemoryBound(to: UInt8.self)
        else { return nil }
        let stride = alpha.bytesPerRow
        let frame = CGRect(x: 0, y: 0, width: width, height: height)
        alpha.clear(frame)
        alpha.draw(image, in: frame)
        var left = width
        var top = height
        var right = -1
        var bottom = -1
        for y in 0..<height {
            let row = data.advanced(by: y * stride)
            for x in 0..<width where row[x * 4 + 3] >= 240 {
                left = min(left, x)
                top = min(top, y)
                right = max(right, x)
                bottom = y
            }
        }
        guard left <= right else { return nil }
        return CGRect(x: left, y: top, width: right - left + 1, height: bottom - top + 1)
    }
}
