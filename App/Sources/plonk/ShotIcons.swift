import AppKit

enum ShotIcons {
    static let close = load("Close")
    static let pin = load("Pin")

    static func load(_ name: String) -> NSImage? {
        Localization.bundle.url(forResource: name, withExtension: "svg", subdirectory: "icon")
            .flatMap(NSImage.init(contentsOf:))
    }
}
