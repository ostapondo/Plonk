import CoreGraphics

struct ScrollShotImage: Sendable {
    private var strips: [CGImage] = []
    private(set) var height = 0
    var width: Int { strips.first?.width ?? 0 }

    mutating func append(_ strip: CGImage) {
        strips.append(strip)
        height += strip.height
    }

    mutating func replaceTail(_ rows: Int, with strip: CGImage) -> Bool {
        if rows > 0 {
            guard let last = strips.last,
                  let remaining = last.cropping(to: CGRect(x: 0, y: 0, width: last.width, height: last.height - rows))
            else { return false }
            strips[strips.count - 1] = remaining
            height -= rows
        }
        append(strip)
        return true
    }

    func render(fitting limit: CGSize? = nil) -> CGImage? {
        guard width > 0 else { return nil }
        if limit == nil, strips.count == 1 { return strips.first }
        let scale = limit.map { min(1, $0.width / CGFloat(width), $0.height / CGFloat(height)) } ?? 1
        let outputWidth = max(1, Int((CGFloat(width) * scale).rounded()))
        let outputHeight = max(1, Int((CGFloat(height) * scale).rounded()))
        guard let context = Self.canvas(width: outputWidth, height: outputHeight) else { return nil }
        var y = 0
        for strip in strips {
            guard !Task.isCancelled else { return nil }
            let top = Int((CGFloat(y) * scale).rounded())
            y += strip.height
            let bottom = Int((CGFloat(y) * scale).rounded())
            guard top < bottom else { continue }
            context.draw(strip, in: CGRect(x: 0, y: outputHeight - bottom, width: outputWidth, height: bottom - top))
        }
        return context.makeImage()
    }

    static func canvas(width: Int, height: Int, data: UnsafeMutableRawPointer? = nil) -> CGContext? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGContext(data: data, width: width, height: height, bitsPerComponent: 8,
                         bytesPerRow: width * 4, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    }
}
