import SwiftUI

// Annotations are stored in unit coordinates of the image (0..1, origin
// top-left) rather than view points. The editor canvas and the export render
// at completely different sizes, and only unit coordinates survive both.
// Stroke width follows the same rule: a fraction of the canvas width.

struct Annotation: Identifiable, Equatable {
    enum RenderLayer: CaseIterable {
        case mosaic
        case drawing
    }

    enum Kind: String, CaseIterable, Identifiable {
        case pen
        case line
        case arrow
        case rectangle
        case ellipse
        case highlight
        case mosaic
        case regionHighlight
        case text
        case stepNumber

        var id: String { rawValue }

        var symbol: String {
            switch self {
            case .pen: return "pencil.tip"
            case .line: return "line.diagonal"
            case .arrow: return "arrow.up.right"
            case .rectangle: return "rectangle"
            case .ellipse: return "circle"
            case .highlight: return "highlighter"
            case .mosaic: return "square.grid.3x3"
            case .regionHighlight: return "rectangle.dashed"
            case .text: return "a"
            case .stepNumber: return "number.circle"
            }
        }

        var editorSymbol: String { self == .pen ? "scribble" : symbol }

        var title: LocalizedStringResource {
            switch self {
            case .pen: return .toolPen
            case .line: return .toolLine
            case .arrow: return .toolArrow
            case .rectangle: return .toolRectangle
            case .ellipse: return .toolEllipse
            case .highlight: return .toolHighlight
            case .mosaic: return .toolMosaic
            case .regionHighlight: return .toolRegionHighlight
            case .text: return .toolText
            case .stepNumber: return .toolStepNumber
            }
        }

        var tracksEveryPoint: Bool { self == .pen || self == .highlight }
        var drawsLineSegment: Bool { self == .line || self == .arrow }
        var shiftConstraint: AnnotationConstraint? {
            switch self {
            case .line, .arrow: return .lineAngle
            case .rectangle, .ellipse, .regionHighlight: return .square
            case .pen, .highlight, .mosaic, .text, .stepNumber: return nil
            }
        }
        var acceptsAPIPoints: Bool { self != .mosaic && self != .regionHighlight && self != .text && self != .stepNumber }

        var renderLayer: RenderLayer {
            switch self {
            case .mosaic: return .mosaic
            case .rectangle, .ellipse, .line, .arrow, .highlight, .pen, .regionHighlight, .text, .stepNumber: return .drawing
            }
        }
    }

    let id = UUID()
    var kind: Kind
    /// Pen and highlight keep every sample, text keeps its anchor, and shapes keep their endpoints.
    var points: [CGPoint]
    var colorIndex: Int
    var width: Double
    var arrowHeadWidth: Double = 0.012
    var mosaicBlockSize: Int?
    var mosaic: ShotMosaic?
    var text: AnnotationText?
    var step: AnnotationStep?

    static let palette = AnnotationColor.allCases.map(\.paint)

    var color: Color { Self.palette[colorIndex.clamped(to: 0...(Self.palette.count - 1))] }

    func rebased(to crop: CGRect) -> Self {
        // Mosaic patches already live in the original bitmap's pixel space.
        guard kind != .mosaic else { return self }
        var mark = self
        mark.points = points.map { ImageFit.unitPoint($0, in: crop) }
        mark.width /= crop.width
        mark.arrowHeadWidth /= crop.width
        mark.text?.pointFraction /= crop.width
        mark.step?.pointFraction /= crop.width
        return mark
    }

    func boundingRect(in size: CGSize) -> CGRect {
        boundingRect { CGPoint(x: $0.x * size.width, y: $0.y * size.height) }
    }

    func boundingRect(mappingPoints convert: (CGPoint) -> CGPoint) -> CGRect {
        guard let first = points.first else { return .zero }
        return CGRect(spanning: convert(first), convert(points.last ?? first))
    }
}

extension Annotation {
    /// Parses a mark sent over the API. Points are 0..1 of the image, origin
    /// top-left, which is the space annotations already live in.
    init?(dict: [String: Any]) {
        guard let rawKind = (dict["kind"] as? String)?.lowercased(),
              let kind = Kind(rawValue: rawKind), kind.acceptsAPIPoints,
              let rawPoints = dict["points"] as? [[String: Any]] else { return nil }

        let points = rawPoints.compactMap { point -> CGPoint? in
            guard let x = (point["x"] as? NSNumber)?.doubleValue,
                  let y = (point["y"] as? NSNumber)?.doubleValue else { return nil }
            return CGPoint(x: x.clamped(to: 0...1), y: y.clamped(to: 0...1))
        }
        guard points.count == rawPoints.count, points.count >= 2 else { return nil }

        let width = (dict["width"] as? NSNumber)?.doubleValue ?? 0.004
        // The API's highlight width is one fifth of the rendered band.
        let widthScale: Double = kind == .highlight ? 5 : 1
        self.init(kind: kind,
                  points: kind.tracksEveryPoint ? points : [points[0], points[points.count - 1]],
                  colorIndex: (dict["color"] as? String)
                      .flatMap { AnnotationColor(rawValue: $0.lowercased()) }?.index ?? 0,
                  width: width.clamped(to: 0.0005...0.1) * widthScale)
    }
}

/// Maps between the editor's view points and the unit space annotations live in.
enum ImageFit {
    /// Where an aspect-fitted image lands inside `container`.
    static func rect(for image: CGSize, in container: CGSize) -> CGRect {
        guard image.width > 0, image.height > 0, container.width > 0, container.height > 0 else {
            return CGRect(origin: .zero, size: container)
        }
        let scale = min(container.width / image.width, container.height / image.height)
        let size = CGSize(width: image.width * scale, height: image.height * scale)
        return CGRect(x: (container.width - size.width) / 2,
                      y: (container.height - size.height) / 2,
                      width: size.width, height: size.height)
    }

    static func unitPoint(_ point: CGPoint, in rect: CGRect) -> CGPoint {
        guard rect.width > 0, rect.height > 0 else { return .zero }
        return CGPoint(x: (point.x - rect.minX) / rect.width, y: (point.y - rect.minY) / rect.height)
    }
}

enum AnnotationRenderer {

    static func draw(_ annotations: [Annotation], on layer: Annotation.RenderLayer,
                     in context: GraphicsContext, size: CGSize,
                     pixelViewport: CGRect?) {
        for annotation in annotations where annotation.kind.renderLayer == layer {
            let width = annotation.width * size.width
            let color = annotation.color

            switch annotation.kind {
            case .pen, .highlight:
                guard let first = annotation.points.first else { continue }
                var path = Path()
                path.move(to: denormalize(first, size))
                for point in annotation.points.dropFirst() { path.addLine(to: denormalize(point, size)) }
                let isHighlight = annotation.kind == .highlight
                context.stroke(
                    path,
                    with: .color(color.opacity(isHighlight ? 0.35 : 1)),
                    style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
                )
            case .rectangle:
                context.stroke(Path(annotation.boundingRect(in: size)), with: .color(color),
                               style: StrokeStyle(lineWidth: width))
            case .regionHighlight:
                let rect = annotation.boundingRect(in: size)
                guard width > 0, !rect.isEmpty else { continue }
                context.stroke(Path(rect), with: .color(color), style: StrokeStyle(lineWidth: width))
            case .ellipse:
                context.stroke(Path(ellipseIn: annotation.boundingRect(in: size)), with: .color(color),
                               style: StrokeStyle(lineWidth: width))
            case .line, .arrow:
                context.stroke(linePath(for: annotation, in: size), with: .color(color),
                               style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            case .text:
                annotation.drawText(in: context, size: size)
            case .stepNumber:
                annotation.drawStep(in: context, size: size)
            case .mosaic:
                guard let mosaic = annotation.mosaic, let pixelViewport else { continue }
                mosaic.draw(in: context, size: size, viewport: pixelViewport)
            }
        }
    }

    static func linePath(for annotation: Annotation, in size: CGSize) -> Path {
        var path = Path()
        guard let first = annotation.points.first, let last = annotation.points.last, first != last else { return path }
        let start = denormalize(first, size)
        let end = denormalize(last, size)
        path.move(to: start)
        path.addLine(to: end)
        guard annotation.kind == .arrow else { return path }

        let head = size.width * max(annotation.width * 4, annotation.arrowHeadWidth)
        let angle = atan2(end.y - start.y, end.x - start.x)
        for offset in [Double.pi * 0.82, -Double.pi * 0.82] {
            path.move(to: end)
            path.addLine(to: CGPoint(x: end.x + cos(angle + offset) * head,
                                     y: end.y + sin(angle + offset) * head))
        }
        return path
    }

    private static func denormalize(_ point: CGPoint, _ size: CGSize) -> CGPoint {
        CGPoint(x: point.x * size.width, y: point.y * size.height)
    }
}

extension NSImage {
    /// Burns annotations into a copy at the capture's native resolution.
    @MainActor
    func annotated(with annotations: [Annotation], pixelViewport: CGRect? = nil) -> NSImage? {
        guard !annotations.isEmpty else { return self }
        let renderSize = pixelViewport?.size ?? size
        let scale = size.width > 0 ? renderSize.width / size.width : 1
        let legend = ShotStepLegend(annotations: annotations, scale: scale)
        let outputSize = CGSize(width: renderSize.width + legend.size.width,
                                height: max(renderSize.height, legend.size.height))
        let canvas = AnnotatedImage(image: self, annotations: annotations, pixelViewport: pixelViewport)
            .frame(width: renderSize.width, height: renderSize.height)
        let renderer = ImageRenderer(content: HStack(alignment: .top, spacing: 0) {
            VStack(spacing: 0) {
                canvas
                if outputSize.height > renderSize.height {
                    Color.white.frame(width: renderSize.width, height: outputSize.height - renderSize.height)
                }
            }
            if !legend.rows.isEmpty {
                legend
                    .frame(height: outputSize.height, alignment: .top)
                    .background(Color.white)
            }
        }
        .frame(width: outputSize.width, height: outputSize.height, alignment: .topLeading))
        renderer.scale = pixelViewport == nil ? ScreenshotManager.nativeScale(of: self) : 1
        if pixelViewport == nil { return renderer.nsImage }
        guard let pixels = renderer.cgImage else { return nil }
        let outputPoints = legend.rows.isEmpty ? size
            : CGSize(width: outputSize.width / scale, height: outputSize.height / scale)
        let rep = NSBitmapImageRep(cgImage: pixels)
        rep.size = outputPoints
        let result = NSImage(size: outputPoints)
        result.addRepresentation(rep)
        return result
    }
}

/// The image with its annotations, rendered on screen and exported as-is.
struct AnnotatedImage: View {
    let image: NSImage
    let annotations: [Annotation]
    var live: Annotation?
    var selectedMark: UUID?
    var pixelViewport: CGRect?
    var mosaicSource: ShotMosaicSource?

    var body: some View {
        let size = pixelViewport?.size ?? image.size
        let aspectRatio = size.width > 0 && size.height > 0 ? size.width / size.height : nil
        AnnotationLayer(image: Image(nsImage: image), annotations: annotations, live: live,
                        selectedMark: selectedMark, pixelViewport: pixelViewport, mosaicSource: mosaicSource)
            .aspectRatio(aspectRatio, contentMode: .fit)
            .clipped()
    }
}
