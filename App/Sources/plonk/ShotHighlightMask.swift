import SwiftUI

enum ShotHighlightMask {
    static func drawRegions(from annotations: [Annotation], in context: GraphicsContext,
                            canvasSize: CGSize, clippedTo bounds: CGRect) {
        let regions = annotations.filter { $0.kind == .regionHighlight }
            .map { $0.boundingRect(in: canvasSize).intersection(bounds) }
            .filter { !$0.isEmpty }
        guard !regions.isEmpty else { return }
        draw(in: context, bounds: bounds, keepingBright: regions)
    }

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
