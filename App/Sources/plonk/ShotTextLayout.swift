import AppKit
import SwiftUI

struct ShotTextLayout {
    static let trailingPadding: CGFloat = 2
    static let outlineStyle = StrokeStyle(lineWidth: 1, dash: [2, 2])

    struct Placement {
        let origin: CGPoint
        let scale: CGFloat
        let fontSize: Int

        func editingBounds(for measured: CGSize) -> CGRect {
            let width = measured.width > 0 ? measured.width + ShotTextLayout.trailingPadding : CGFloat(fontSize)
            return CGRect(x: 0, y: 0, width: width, height: max(measured.height, CGFloat(fontSize) * 1.2))
        }

        func frame(for bounds: CGRect) -> CGRect {
            CGRect(x: origin.x, y: origin.y, width: bounds.width * scale, height: bounds.height * scale)
        }
    }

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
        var size = CGSize(width: 0, height: manager.extraLineFragmentUsedRect.maxY)
        // The container's used rect can include the full-width selection area of a line break.
        manager.enumerateLineFragments(forGlyphRange: manager.glyphRange(for: container)) { _, used, _, _, _ in
            size.width = max(size.width, used.maxX)
            size.height = max(size.height, used.maxY)
        }
        return size
    }
}
