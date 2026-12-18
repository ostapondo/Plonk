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

    static func load(_ name: String) -> NSImage? {
        Localization.bundle.url(forResource: name, withExtension: "svg", subdirectory: "icon")
            .flatMap(NSImage.init(contentsOf:))
    }
}
