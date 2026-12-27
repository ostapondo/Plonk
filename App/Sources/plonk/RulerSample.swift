import CoreGraphics
import Foundation

/// The toolbar the Ruler page measures as an example: a plain bar with two
/// faint lines across it. Measured by the ruler's own `EdgeDetector`, so the
/// page shows what the sensitivity it is set to would find: a low one stops at
/// the faint lines, any other runs to the ends of the bar.
enum RulerSample {
    static let bar = CGSize(width: 520, height: 64)
    /// The faint lines, from the left of the bar.
    static let lines: [CGFloat] = [176, 400]
    /// Where the pointer is, from the top left of the bar.
    static let pointer = CGPoint(x: 336, y: 32)

    /// Grey levels. The lines are the faintest thing a real toolbar draws; the
    /// step off the bar is past every tolerance there is.
    private static let face = 60
    private static let line = 68
    private static let around = 200

    /// The bar with a pixel of what is around it on every side.
    private static let grid: PixelGrid = {
        let width = Int(bar.width) + 2
        let height = Int(bar.height) + 2
        var data = Data(capacity: width * height * 4)
        for y in 0..<height {
            for x in 0..<width {
                let inside = x > 0 && y > 0 && x < width - 1 && y < height - 1
                let level = !inside ? around : lines.contains(CGFloat(x - 1)) ? line : face
                data.append(contentsOf: [UInt8(level), UInt8(level), UInt8(level), 255])
            }
        }
        return PixelGrid(width: width, height: height, bytesPerRow: width * 4, bytesPerPixel: 4, data: data)
    }()

    /// In the bar's own space, from its top left.
    static func measurement(tolerance: Int) -> RulerMeasurement {
        let point = CGPoint(x: pointer.x + 1, y: pointer.y + 1)
        let found =
            EdgeDetector.spans(in: grid, at: point, tolerance: tolerance)?.offsetBy(dx: -1, dy: -1)
            ?? CGRect(origin: .zero, size: bar)
        return RulerMeasurement(kind: .spans, screen: 0, rect: found, scale: 1)
    }
}
