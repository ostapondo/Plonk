import AppKit

enum QuickShotIcon {
    static func image(_ name: String, side: CGFloat = 24) -> NSImage? {
        guard let url = Localization.bundle.url(forResource: name, withExtension: "svg", subdirectory: "icon"),
              let image = NSImage(contentsOf: url) else { return nil }
        image.isTemplate = true
        image.size = CGSize(width: side, height: side)
        return image
    }
}
