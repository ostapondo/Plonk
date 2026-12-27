import CoreGraphics
import Testing

@testable import plonk

struct AnnotationHitTestTests {
    private let view = CGSize(width: 256, height: 128)
    private let pixels = CGRect(x: 16, y: 32, width: 512, height: 256)

    private func mark(
        _ kind: Annotation.Kind, width: Double, from start: CGPoint = CGPoint(x: 0.25, y: 0.25),
        to end: CGPoint = CGPoint(x: 0.75, y: 0.75)
    ) -> Annotation {
        Annotation(kind: kind, points: [start, end], colorIndex: 0, width: width / view.width)
    }

    @Test(
        arguments: [Annotation.Kind.rectangle, .ellipse, .line, .arrow, .pen, .highlight],
        [1.0, 2.0, 4.0, 8.0, 9.0, 12.0, 20.0])
    func strokeReachIncludesTheBoundaryOnBothSides(_ kind: Annotation.Kind, width: Double) {
        let horizontal = kind != .rectangle && kind != .ellipse
        let end = CGPoint(x: 0.75, y: horizontal ? 0.25 : 0.75)
        let stroke = mark(kind, width: width, to: end)
        let hit = AnnotationHitTest(annotations: [stroke], selected: nil)
        let reach = max(width, 8) / 2
        for side in [-1.0, 1.0] {
            for distance in [reach - 0.125, reach, reach + 0.125] {
                let point = CGPoint(x: 128, y: 32 + side * distance)
                #expect(hit.frontMark(at: point, size: view, viewport: pixels) == (distance <= reach ? stroke : nil))
            }
        }
    }

    @Test func zoomUsesTheDisplayedStrokeWidthAndKeepsTheMinimumInViewPoints() {
        let line = mark(.line, width: 8, to: CGPoint(x: 0.75, y: 0.25))
        let hit = AnnotationHitTest(annotations: [line], selected: nil)
        func findsLine(at distance: CGFloat, scale: CGFloat) -> Bool {
            let point = CGPoint(x: 128 * scale, y: 32 * scale + distance)
            let size = CGSize(width: view.width * scale, height: view.height * scale)
            return hit.frontMark(at: point, size: size, viewport: pixels) == line
        }
        #expect(findsLine(at: 4, scale: 0.5))
        #expect(!findsLine(at: 4.125, scale: 0.5))
        #expect(findsLine(at: 8, scale: 2))
        #expect(!findsLine(at: 8.125, scale: 2))
    }

    @Test func artworkWinsOverToleranceAndTheFrontMarkWinsWithinEach() {
        let back = mark(.line, width: 2, to: CGPoint(x: 0.75, y: 0.25))
        let front = mark(
            .line, width: 2, from: CGPoint(x: 0.25, y: 35.0 / 128),
            to: CGPoint(x: 0.75, y: 35.0 / 128))
        let hit = AnnotationHitTest(annotations: [back, front], selected: nil)
        #expect(hit.frontMark(at: CGPoint(x: 128, y: 32), size: view, viewport: pixels) == back)
        #expect(hit.frontMark(at: CGPoint(x: 128, y: 33.5), size: view, viewport: pixels) == front)
        let overlap = mark(.line, width: 2, to: CGPoint(x: 0.75, y: 0.25))
        #expect(
            AnnotationHitTest(annotations: [back, overlap], selected: nil)
                .frontMark(at: CGPoint(x: 128, y: 32), size: view, viewport: pixels) == overlap)
    }

    @Test func toleranceWinsOverTheSelectedDash() throws {
        let ellipse = mark(.ellipse, width: 1)
        let controls = ShapeControls(ellipse, size: view, viewport: pixels)
        let dash = try #require((76...86).map { CGPoint(x: $0, y: 32) }.first(where: controls.containsOutline))
        let line = mark(.line, width: 1, from: CGPoint(x: 0.25, y: 35.0 / 128), to: CGPoint(x: 0.5, y: 35.0 / 128))
        let hits = AnnotationHitTest(annotations: [ellipse, line], selected: ellipse)
        #expect(hits.hit(at: dash, size: view, viewport: pixels, drawing: true)?.mark == line)
    }

    @Test(arguments: [Annotation.Kind.mosaic, .regionHighlight])
    func areaReachDependsOnTheActiveTool(_ kind: Annotation.Kind) throws {
        var area = mark(kind, width: 0)
        if kind == .mosaic {
            let context = try #require(
                CGContext(
                    data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            let rect = CGRect(x: 144, y: 96, width: 256, height: 128)
            area.mosaic = ShotMosaic(rect: rect, image: try #require(context.makeImage()), sampledRect: rect)
        }
        let hit = AnnotationHitTest(annotations: [area], selected: nil)
        for x in [58, 60, 64, 68, 70] {
            #expect(hit.frontMark(at: CGPoint(x: x, y: 64), size: view, viewport: pixels, drawing: true) == area)
        }
        for x in [57, 71, 128] {
            #expect(hit.frontMark(at: CGPoint(x: x, y: 64), size: view, viewport: pixels, drawing: true) == nil)
        }
        #expect(hit.frontMark(at: CGPoint(x: 128, y: 64), size: view, viewport: pixels) == area)
        #expect(hit.frontMark(at: CGPoint(x: 60, y: 64), size: view, viewport: pixels) == nil)

        let line = mark(
            .line, width: 1, from: CGPoint(x: 67.0 / 256, y: 0.25),
            to: CGPoint(x: 67.0 / 256, y: 0.75))
        let overlap = AnnotationHitTest(annotations: [area, line], selected: nil)
        #expect(overlap.frontMark(at: CGPoint(x: 64, y: 64), size: view, viewport: pixels, drawing: true) == area)
        #expect(overlap.frontMark(at: CGPoint(x: 67, y: 64), size: view, viewport: pixels, drawing: true) == line)
    }

    @Test func regionHighlightStrokeCanExtendPastTheEdgeTolerance() {
        let area = mark(.regionHighlight, width: 20)
        let hit = AnnotationHitTest(annotations: [area], selected: nil)
        for x in [55, 73] {
            #expect(hit.frontMark(at: CGPoint(x: x, y: 64), size: view, viewport: pixels, drawing: true) == area)
        }
        #expect(hit.frontMark(at: CGPoint(x: 75, y: 64), size: view, viewport: pixels, drawing: true) == nil)
    }
}
