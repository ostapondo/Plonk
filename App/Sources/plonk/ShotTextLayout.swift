import AppKit
import SwiftUI

struct ShotTextLayout {
    private let storage: NSTextStorage
    private let manager = NSLayoutManager()
    let container = Self.makeContainer()

    init(_ text: String, style: AnnotationStyle) {
        storage = NSTextStorage(string: text, attributes: Self.attributes(for: style))
        storage.addLayoutManager(manager)
        manager.addTextContainer(container)
        manager.ensureLayout(for: container)
    }

    var size: CGSize { Self.size(of: container) }

    func draw() {
        let glyphs = manager.glyphRange(for: container)
        manager.drawGlyphs(forGlyphRange: glyphs, at: .zero)
    }

    static func makeContainer() -> NSTextContainer {
        let container = NSTextContainer(size: CGSize(width: CGFloat.greatestFiniteMagnitude,
                                                      height: CGFloat.greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        return container
    }

    static func attributes(for style: AnnotationStyle) -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .left
        return [.font: NSFont.systemFont(ofSize: CGFloat(style.width)),
                .foregroundColor: NSColor(style.color.paint),
                .paragraphStyle: paragraph]
    }

    static func size(of container: NSTextContainer) -> CGSize {
        guard let manager = container.layoutManager else { return .zero }
        manager.ensureLayout(for: container)
        let used = manager.usedRect(for: container)
        return CGSize(width: used.maxX, height: max(used.maxY, manager.extraLineFragmentUsedRect.maxY))
    }
}
