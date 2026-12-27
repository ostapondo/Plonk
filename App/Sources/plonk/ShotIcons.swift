import AppKit

enum ShotIcons {
    static let close = load("Close")
    static let pin = load("Pin")
    static let undo = load("Undo")
    static let redo = load("Redo")
    static let annotations = [
        Annotation.Kind.rectangle: load("Rectangle"),
        .ellipse: load("Circle"),
        .line: load("Line"),
        .arrow: load("Arrow"),
        .pen: load("Pen"),
        .highlight: load("Highlighter"),
        .mosaic: load("Mosaic"),
        .regionHighlight: load("RegionHighlight"),
        .text: load("Text"),
        .stepNumber: load("Number"),
    ].compactMapValues { $0 }

    static func load(_ name: String, templateSide: CGFloat? = nil) -> NSImage? {
        guard let url = Localization.bundle.url(forResource: name, withExtension: "svg", subdirectory: "icon"),
            let image = NSImage(contentsOf: url)
        else { return nil }
        if let templateSide {
            image.isTemplate = true
            image.size = CGSize(width: templateSide, height: templateSide)
        }
        return image
    }
}
