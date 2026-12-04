import AppKit
import Testing
@testable import plonk

@MainActor
struct ShotTextAnnotationTests {
    private let start = CGPoint(x: 0.25, y: 0.25)

    private func draft(_ content: String = "", style: AnnotationStyle = .init(width: 24)) -> Annotation {
        Annotation.text(at: start, content: content, style: style, captureWidth: 800)
    }

    @Test func oldConfigGetsTextDefaultsAndSavedValuesAreBounded() throws {
        let old = try Config.decode(Data("""
        {"shotAnnotationStyles":{"arrow":{"width":8,"color":"blue"}}}
        """.utf8))
        #expect(old.shotAnnotationStyles.text == AnnotationStyle(width: 24))
        #expect(old.shotAnnotationStyles.arrow.color == .blue)

        let directory = TempDir()
        let store = ConfigStore(directory: directory.url)
        store.update { $0.shotAnnotationStyles.text = AnnotationStyle(width: 145, color: .green) }
        #expect(store.config.shotAnnotationStyles.text == AnnotationStyle(width: 144, color: .green))
        let restored = ConfigStore(directory: directory.url)
        restored.load()
        #expect(restored.config.shotAnnotationStyles.text == store.config.shotAnnotationStyles.text)
    }

    @Test func emptyDraftAndNoOpEditKeepRedoAndRestoreOriginalStyle() {
        var history = AnnotationHistory()
        let original = draft("  原文\n  ", style: .init(width: 30, color: .blue))
        history.commitText(original)
        history.commitText(draft("later"))
        history.undo()
        #expect(history.annotations == [original])
        history.commitText(draft(" \n\t"))
        var changed = original
        changed.text?.content = "\n "
        changed.colorIndex = AnnotationColor.white.index
        changed.text?.fontSize = 42
        history.commitText(changed)
        history.commitText(original)
        #expect(history.annotations == [original])
        #expect(history.canRedo)
        history.redo()
        #expect(history.annotations.count == 2)
    }

    @Test func editAndDeleteAreSingleStepsInMixedHistory() {
        var history = AnnotationHistory()
        let first = draft("under")
        history.commitText(first)
        history.begin(.rectangle, at: .zero, color: 0, width: 0.02)
        history.end(at: start)
        let last = draft("over")
        history.commitText(last)
        let originalOrder = history.annotations.map(\.id)
        var revised = first
        revised.text?.content = "first\nsecond"
        revised.text?.fontSize = 36
        revised.colorIndex = AnnotationColor.green.index
        history.commitText(revised)
        history.deleteText(id: first.id)
        #expect(history.annotations.map(\.kind) == [.rectangle, .text])
        history.undo()
        #expect(history.annotations.map(\.id) == originalOrder)
        #expect(history.annotations.first == revised)
        history.undo()
        #expect(history.annotations.first == first)
        history.undo()
        #expect(history.annotations.count == 2)
        history.commitText(draft("new"))
        #expect(!history.canRedo)
    }

    @Test func croppedHistoryKeepsFontPixelsLineWidthAndBothDirections() throws {
        var history = AnnotationHistory()
        let mark = draft("A long line that crosses the viewport\nSecond line")
        history.commitText(mark)
        var updated = mark
        updated.text?.fontSize = 36
        history.commitText(updated)
        history.undo()

        let size = CGSize(width: 1600, height: 1200)
        let crop = CGRect(x: 0.3, y: 0.2, width: 0.5, height: 0.6)
        let croppedSize = CGSize(width: size.width * crop.width, height: size.height * crop.height)
        var rebased = history.rebased(to: crop)
        let before = try #require(rebased.annotations.first)
        #expect(before.points[0].x < 0)
        #expect(before.text?.fontSize == 24)
        #expect(abs(mark.textBounds(in: size).width - before.textBounds(in: croppedSize).width) < 0.001)

        rebased.redo()
        #expect(rebased.annotations.first?.text?.fontSize == 36)
        rebased.undo()
        rebased.undo()
        #expect(rebased.annotations.isEmpty)
        rebased.redo()
        #expect(rebased.annotations.first == before)
    }

    @Test func onlyVisibleTextCanBeHitAndLastTextWins() {
        var history = AnnotationHistory()
        let under = draft("underneath")
        let top = draft("above")
        history.commitText(under)
        history.commitText(top)
        let frame = CGRect(x: 10, y: 20, width: 800, height: 600)
        let inside = CGPoint(x: 212, y: 173)
        #expect(history.text(at: inside, in: frame, clippedTo: frame)?.id == top.id)
        #expect(history.text(at: inside, in: frame, clippedTo: frame.insetBy(dx: 220, dy: 0)) == nil)
        #expect(history.text(at: .zero, in: frame, clippedTo: frame) == nil)
    }

    @Test func textToolSymbolsAreAvailableForBothToolbars() {
        #expect(NSImage(systemSymbolName: Annotation.Kind.text.symbol, accessibilityDescription: nil) != nil)
        #expect(String(localized: .toolTextEditorGlyph) == "T")
        #expect(!Annotation.Kind.text.acceptsAPIPoints)
    }

    @Test func clickMovesAnEmptyDraftAndAnActiveDraftUsesItsOwnHistory() throws {
        _ = NSApplication.shared
        let session = ShotAnnotationState(defaults: .init())
        session.tool = .text
        let markup = ShotMarkup()
        let frame = CGRect(x: 0, y: 0, width: 800, height: 600)
        markup.input.setViewport(image: frame, clip: frame)
        let first = CGPoint(x: 40, y: 70)
        let second = CGPoint(x: 350, y: 250)
        markup.clickText(at: first, count: 1, image: frame, clip: frame, captureWidth: 800, session: session)
        markup.clickText(at: second, count: 1, image: frame, clip: frame, captureWidth: 800, session: session)
        let editor = try #require(markup.input.subviews.first as? NSTextView)
        #expect(editor.frame.origin == second)
        #expect(!markup.canUndo)
        #expect(markup.history.annotations.isEmpty)

        editor.insertText("Edited", replacementRange: NSRange(location: NSNotFound, length: 0))
        #expect(markup.canUndo)
        markup.stepHistory(redo: false)
        #expect(editor.string.isEmpty)
        markup.stepHistory(redo: true)
        #expect(editor.string == "Edited")

        editor.setSelectedRange(NSRange(location: 2, length: 0))
        markup.textStyle(session).wrappedValue = .init(width: 42, color: .green)
        #expect(editor.selectedRange().location == 2)
        #expect((editor.textStorage?.attribute(.font, at: 0, effectiveRange: nil) as? NSFont)?.pointSize == 42)
        markup.stepHistory(redo: false)
        #expect(markup.draft?.textStyle?.width == 24)
        markup.stepHistory(redo: true)
        #expect(markup.draft?.textStyle?.width == 42)
        markup.input.setViewport(image: CGRect(origin: .zero, size: CGSize(width: 400, height: 300)),
                                 clip: CGRect(origin: .zero, size: CGSize(width: 400, height: 300)))
        #expect(editor.frame.origin == CGPoint(x: 175, y: 125))
        #expect(editor.frame.height == editor.bounds.height / 2)

        editor.cancelOperation(nil)
        #expect(markup.draft == nil)
        #expect(markup.history.annotations.first?.text?.content == "Edited")
        #expect(markup.history.annotations.first?.textStyle == AnnotationStyle(width: 42, color: .green))
        #expect(session.styles.text == AnnotationStyle(width: 24))
        markup.stepHistory(redo: false)
        #expect(markup.history.annotations.isEmpty)
    }


    @Test func unfinishedCompositionIsExcludedWhenAControlCommitsTheDraft() throws {
        _ = NSApplication.shared
        let frame = CGRect(x: 0, y: 0, width: 800, height: 600)
        let session = ShotAnnotationState(defaults: .init())
        session.tool = .text
        let markup = ShotMarkup()
        markup.input.setViewport(image: frame, clip: frame)
        markup.clickText(at: start, count: 1, image: frame, clip: frame, captureWidth: 800, session: session)
        let editor = try #require(markup.input.subviews.first as? NSTextView)
        editor.insertText("原文", replacementRange: NSRange(location: NSNotFound, length: 0))
        editor.setMarkedText("ceshi", selectedRange: NSRange(location: 5, length: 0),
                             replacementRange: NSRange(location: 0, length: 2))
        #expect(editor.hasMarkedText())
        #expect(editor.string == "ceshi")
        markup.finishText()
        #expect(markup.history.annotations.first?.text?.content == "原文")
    }

    @Test(arguments: ["8", "144", "145", "7", "", "8.5", "１４４"])
    func fontSizeAcceptsOnlyWholeNumbersInRange(_ draft: String) {
        let expected = ["8": 8, "144": 144, "１４４": 144]
        #expect(AnnotationStyle.parseWidth(draft, in: Annotation.Kind.text.widthRange) == expected[draft])
    }

}
