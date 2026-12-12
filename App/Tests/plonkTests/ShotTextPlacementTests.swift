import AppKit
import Testing
@testable import plonk

@MainActor
struct ShotTextPlacementTests {
    @Test(arguments: [0.5, 1.25])
    func editorAndCommittedTextSharePlacementInAClippedViewport(scale: CGFloat) throws {
        _ = NSApplication.shared
        let image = CGRect(x: 30, y: 40, width: 800 * scale, height: 600 * scale)
        let clip = image.insetBy(dx: 15, dy: 20)
        let mark = Annotation.text(at: CGPoint(x: 0.6, y: 0.4), content: "第一行\nlong second line\n",
                                   style: .init(width: 36, color: .blue), captureWidth: 800)
        let input = ShotTextInput()
        input.setViewport(image: image, clip: clip)
        input.begin(mark, caretAt: nil)
        let editor = try #require(input.subviews.first as? NSTextView)
        let committed = mark.textBounds(in: image).offsetBy(dx: -clip.minX, dy: -clip.minY)

        #expect(input.frame == clip)
        #expect(abs(editor.frame.minX - committed.minX) < 0.001)
        #expect(abs(editor.frame.minY - committed.minY) < 0.001)
        #expect(abs(editor.frame.width - committed.width) < 0.001)
        #expect(abs(editor.frame.height - committed.height) < 0.001)
    }
}
