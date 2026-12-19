import CoreGraphics

struct AnnotationPreview {
    let annotations: [Annotation]
    var live: Annotation?

    func resolved(source: ShotMosaicSource? = nil, clip: CGRect? = nil) -> [Annotation] {
        guard var mark = live else { return annotations }
        if mark.kind == .mosaic, !mark.points.isEmpty {
            mark.mosaic = source?.render(mark, clippedTo: clip)
        }
        var result = annotations
        if let index = result.firstIndex(where: { $0.id == mark.id }) {
            result[index] = mark
        } else {
            result.append(mark)
        }
        return result
    }
}
