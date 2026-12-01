import SwiftUI

enum ShotHighlightMask {
    static func draw(in context: GraphicsContext, bounds: CGRect, keepingBright regions: [CGRect]) {
        let holes = Path { path in
            for region in regions { path.addRect(region) }
        }
        var shade = context
        // Nonzero winding keeps overlapping rectangles in the hole.
        if !holes.isEmpty { shade.clip(to: holes, options: .inverse) }
        shade.fill(Path(bounds), with: .color(.black.opacity(0.6)))
    }
}
