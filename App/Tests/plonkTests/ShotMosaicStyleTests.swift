import AppKit
import Foundation
import Testing

@testable import plonk

struct ShotMosaicStyleTests {
    private let range = Annotation.Kind.mosaic.widthRange

    @Test func legacyConfigKeepsOtherToolsAndNewDefaultPersists() throws {
        let dir = TempDir()
        let json = """
            {"shotAnnotationStyles":{"rectangle":{"width":11,"color":"green"}}}
            """
        try Data(json.utf8).write(to: dir.url.appendingPathComponent("config.json"))
        let store = ConfigStore(directory: dir.url)
        store.load()
        #expect(store.loadFailure == nil)
        #expect(store.config.shotAnnotationStyles.mosaicBlockSize == 16)
        store.update { $0.shotAnnotationStyles.mosaicBlockSize = 28 }

        let reopened = ConfigStore(directory: dir.url)
        reopened.load()
        #expect(reopened.config.shotAnnotationStyles.mosaicBlockSize == 28)
        #expect(reopened.config.shotAnnotationStyles.rectangle == .init(width: 11, color: .green))
        reopened.update { $0.shotAnnotationStyles.mosaicBlockSize = 100 }
        #expect(reopened.config.shotAnnotationStyles.mosaicBlockSize == 64)
    }

    @Test(arguments: [
        DragCase(8, 0, 18), DragCase(0, 8, 18), DragCase(-8, 0, 14), DragCase(0, -8, 14),
        DragCase(2, 2, 17), DragCase(8, -8, 16), DragCase(-3, 0, 16),
        DragCase(-80, 0, 4), DragCase(0, 240, 64),
    ])
    func dialUsesSignedMovementAndClampsToMosaicBounds(_ drag: DragCase) {
        #expect(
            AnnotationStyle.draggedWidth(
                from: 16, horizontal: drag.horizontal,
                vertical: drag.vertical, in: range) == drag.expected)
    }

    @MainActor
    @Test
    func quickActionsOffersOnlyEditorCopyAndSaveOutputs() {
        _ = NSApplication.shared
        var outputs: [QuickShotOutput] = []
        let toolbar = QuickShotToolbar(fixed: false) { action in
            if case .output(let output) = action { outputs.append(output) }
        }
        for case let button as QuickShotButton in toolbar.subviews {
            #expect(button.image?.size == CGSize(width: 24, height: 24))
            #expect(button.image?.isTemplate == true)
            button.performClick(nil)
        }
        #expect(outputs == [.editor, .save, .saveAs, .copy])
    }

    @Test func drawingSnapshotsSizeAndHandoffKeepsTheTemporaryValue() {
        var defaults = AnnotationStyles()
        defaults.mosaicBlockSize = 20
        let capture = ShotAnnotationState(defaults: defaults)
        capture.tool = .mosaic
        capture.styles.mosaicBlockSize = 32
        var interaction = AnnotationInteraction()
        #expect(capture.beginMark(in: &interaction, at: .zero, viewWidth: 200))
        capture.styles.mosaicBlockSize = 24
        #expect(interaction.live?.mosaicBlockSize == 32)
        capture.tool = .rectangle
        capture.tool = .mosaic
        capture.enterEditor()
        #expect(capture.tool == .mosaic)
        #expect(capture.beginMark(in: &interaction, at: .zero, viewWidth: 400))
        #expect(interaction.live?.mosaicBlockSize == 24)
        #expect(ShotAnnotationState(defaults: defaults).styles.mosaicBlockSize == 20)
    }

    struct DragCase {
        let horizontal: CGFloat
        let vertical: CGFloat
        let expected: Int

        init(_ horizontal: CGFloat, _ vertical: CGFloat, _ expected: Int) {
            self.horizontal = horizontal
            self.vertical = vertical
            self.expected = expected
        }
    }
}
