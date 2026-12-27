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
        let old = try Config.decode(
            Data(
                """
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

    @Test func emptyNewDraftAndNoOpEditKeepRedo() {
        var interaction = AnnotationInteraction()
        let original = draft("  原文\n  ", style: .init(width: 30, color: .blue))
        interaction.commitText(original)
        interaction.commitText(draft("later"))
        interaction.undo()
        #expect(interaction.annotations == [original])
        interaction.commitText(draft(" \n\t"))
        interaction.commitText(original)
        #expect(interaction.annotations == [original])
        #expect(interaction.canRedo)
        interaction.redo()
        #expect(interaction.annotations.count == 2)
    }

    @Test func editAndDeleteAreSingleStepsInMixedHistory() {
        var interaction = AnnotationInteraction()
        let first = draft("under")
        interaction.commitText(first)
        interaction.begin(.rectangle, at: .zero, color: 0, width: 0.02)
        interaction.end(at: start)
        let last = draft("over")
        interaction.commitText(last)
        let originalOrder = interaction.annotations.map(\.id)
        var revised = first
        revised.text?.content = "first\nsecond"
        revised.text?.fontSize = 36
        revised.colorIndex = AnnotationColor.green.index
        interaction.commitText(revised)
        interaction.remove(id: first.id)
        #expect(interaction.annotations.map(\.kind) == [.rectangle, .text])
        interaction.undo()
        #expect(interaction.annotations.map(\.id) == originalOrder)
        #expect(interaction.annotations.first == revised)
        interaction.undo()
        #expect(interaction.annotations.first == first)
        interaction.undo()
        #expect(interaction.annotations.count == 2)
        interaction.commitText(draft("new"))
        #expect(!interaction.canRedo)
    }

    @Test func croppedHistoryKeepsFontPixelsLineWidthAndBothDirections() throws {
        var interaction = AnnotationInteraction()
        let mark = draft("A long line that crosses the viewport\nSecond line")
        interaction.commitText(mark)
        var updated = mark
        updated.text?.fontSize = 36
        interaction.commitText(updated)
        interaction.undo()

        let size = CGSize(width: 1600, height: 1200)
        let crop = CGRect(x: 0.3, y: 0.2, width: 0.5, height: 0.6)
        let croppedSize = CGSize(width: size.width * crop.width, height: size.height * crop.height)
        var rebased = interaction.history.rebased(to: crop)
        let before = try #require(rebased.annotations.first)
        #expect(before.points[0].x < 0)
        #expect(before.text?.fontSize == 24)
        let bounds = mark.textBounds(in: CGRect(origin: .zero, size: size))
        let croppedBounds = before.textBounds(in: CGRect(origin: .zero, size: croppedSize))
        #expect(abs(bounds.width - croppedBounds.width) < 0.001)

        rebased.redo()
        #expect(rebased.annotations.first?.text?.fontSize == 36)
        rebased.undo()
        rebased.undo()
        #expect(rebased.annotations.isEmpty)
        rebased.redo()
        #expect(rebased.annotations.first == before)
    }

    @Test func onlyVisibleTextCanBeHitAndLastTextWins() {
        var interaction = AnnotationInteraction()
        let under = draft("underneath")
        let top = draft("above")
        interaction.commitText(under)
        interaction.commitText(top)
        let frame = CGRect(x: 10, y: 20, width: 800, height: 600)
        let inside = CGPoint(x: 212, y: 173)
        #expect(interaction.hitTest.text(at: inside, in: frame, clippedTo: frame)?.id == top.id)
        #expect(interaction.hitTest.text(at: inside, in: frame, clippedTo: frame.insetBy(dx: 220, dy: 0)) == nil)
        #expect(interaction.hitTest.text(at: .zero, in: frame, clippedTo: frame) == nil)
    }

    @Test func textToolHasAnSVGAndSystemSymbolFallback() {
        #expect(NSImage(systemSymbolName: Annotation.Kind.text.symbol, accessibilityDescription: nil) != nil)
        #expect(ShotIcons.annotations[.text]?.size == CGSize(width: 24, height: 24))
        #expect(!Annotation.Kind.text.acceptsAPIPoints)
    }

    @Test(arguments: [false, true])
    func selectionHighlightStaysWithinEachLine(includesBlankLine: Bool) throws {
        _ = NSApplication.shared
        let input = ShotTextInput()
        let frame = CGRect(x: 0, y: 0, width: 360, height: 120)
        input.setViewport(image: frame, clip: frame)
        let newline = includesBlankLine ? "\n\n" : "\n"
        input.begin(draft("short\(newline)Much longer text"), caretAt: nil)
        let editor = try #require(input.subviews.first as? NSTextView)
        let manager = try #require(editor.layoutManager)
        let container = try #require(editor.textContainer)
        editor.selectedTextAttributes = [.backgroundColor: NSColor.systemBlue]
        let selection = "hort\(newline)Mu"
        editor.setSelectedRange((editor.string as NSString).range(of: selection))
        let context = try #require(
            CGContext(
                data: nil, width: Int(frame.width), height: Int(frame.height),
                bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.translateBy(x: 0, y: frame.height)
        context.scaleBy(x: 1, y: -1)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        let origin = CGPoint(x: 0, y: 0.5)
        manager.drawBackground(forGlyphRange: manager.glyphRange(for: container), at: origin)
        NSGraphicsContext.restoreGraphicsState()
        let bitmap = NSBitmapImageRep(cgImage: try #require(context.makeImage()))
        func alpha(at x: Int, lineStartingAt character: Int, atTop: Bool = false) throws -> CGFloat {
            let glyph = manager.glyphIndexForCharacter(at: character)
            let line = manager.lineFragmentUsedRect(forGlyphAt: glyph, effectiveRange: nil)
            let y = (atTop ? line.minY : line.midY) + origin.y
            return try #require(bitmap.colorAt(x: x, y: Int(y))).alphaComponent
        }

        #expect(try alpha(at: 5, lineStartingAt: 0) == 0)
        #expect(try alpha(at: 26, lineStartingAt: 0) > 0)
        #expect(try alpha(at: 80, lineStartingAt: 0) == 0)
        if includesBlankLine {
            #expect(try alpha(at: 1, lineStartingAt: 6) > 0)
            #expect(try alpha(at: 8, lineStartingAt: 6) == 0)
        }
        let lastLine = 5 + newline.count
        #expect(try alpha(at: 5, lineStartingAt: lastLine) > 0)
        #expect(try alpha(at: 80, lineStartingAt: lastLine) == 0)
        #expect(try alpha(at: 80, lineStartingAt: lastLine, atTop: true) == 0)
        #expect((editor.string as NSString).substring(with: editor.selectedRange()) == selection)
    }

    @Test func clickMovesAnEmptyDraftAndUndoGroupsTheActiveDraftWithItsStyle() throws {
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

        editor.setSelectedRange(NSRange(location: 2, length: 0))
        markup.textStyle(session).wrappedValue = .init(width: 42, color: .green)
        #expect(editor.selectedRange().location == 2)
        #expect((editor.textStorage?.attribute(.font, at: 0, effectiveRange: nil) as? NSFont)?.pointSize == 42)
        markup.input.setViewport(
            image: CGRect(origin: .zero, size: CGSize(width: 400, height: 300)),
            clip: CGRect(origin: .zero, size: CGSize(width: 400, height: 300)))
        #expect(editor.frame.origin == CGPoint(x: 175, y: 125))
        #expect(editor.frame.height == editor.bounds.height / 2)

        markup.stepHistory(redo: false)
        #expect(markup.draft == nil)
        #expect(markup.history.annotations.isEmpty)
        markup.stepHistory(redo: true)
        #expect(markup.history.annotations.first?.text?.content == "Edited")
        #expect(markup.history.annotations.first?.textStyle == AnnotationStyle(width: 42, color: .green))
        markup.clickText(at: first, count: 1, image: frame, clip: frame, captureWidth: 800, session: session)
        #expect(markup.draft?.textStyle == AnnotationStyle(width: 42, color: .green))
        markup.finishText()
        markup.stepHistory(redo: false)
        #expect(markup.history.annotations.isEmpty)
    }

    @Test func stylingOlderTextCarriesOnlyTheChangedAttributeIntoTheNextText() {
        _ = NSApplication.shared
        let defaults = AnnotationStyles(text: .init(width: 42, color: .green))
        let session = ShotAnnotationState(defaults: defaults)
        session.tool = .text
        var interaction = AnnotationInteraction()
        let original = draft("Original", style: .init(width: 30, color: .blue))
        interaction.commitText(original)
        let markup = ShotMarkup(history: interaction.history)
        let frame = CGRect(x: 0, y: 0, width: 800, height: 600)
        markup.input.setViewport(image: frame, clip: frame)
        let oldText = CGPoint(x: 212, y: 155)
        markup.clickText(at: oldText, count: 1, image: frame, clip: frame, captureWidth: 800, session: session)
        let style = markup.textStyle(session)
        #expect(style.wrappedValue == original.textStyle)
        #expect(session.styles.text == defaults.text)

        style.color.wrappedValue = .white
        #expect(markup.history.annotations.first?.textStyle == AnnotationStyle(width: 30, color: .white))
        #expect(session.styles.text == AnnotationStyle(width: 42, color: .white))

        markup.clickText(at: oldText, count: 2, image: frame, clip: frame, captureWidth: 800, session: session)
        style.width.wrappedValue = 36
        markup.finishText()
        let next = CGPoint(x: 350, y: 250)
        markup.clickText(at: next, count: 1, image: frame, clip: frame, captureWidth: 800, session: session)
        #expect(markup.draft?.textStyle == AnnotationStyle(width: 36, color: .white))
        #expect(ShotAnnotationState(defaults: defaults).styles.text == defaults.text)
    }

    @Test func markedTextResizesTheEditorBeforeConfirmation() throws {
        _ = NSApplication.shared
        let input = ShotTextInput()
        let frame = CGRect(x: 0, y: 0, width: 800, height: 600)
        input.setViewport(image: frame, clip: frame)
        input.begin(draft(), caretAt: nil)
        let editor = try #require(input.subviews.first as? NSTextView)
        let emptyWidth = editor.bounds.width
        let currentSelection = NSRange(location: NSNotFound, length: 0)

        editor.setMarkedText(
            "ceshi", selectedRange: NSRange(location: 5, length: 0), replacementRange: currentSelection)
        let shortWidth = editor.bounds.width
        #expect(editor.hasMarkedText())
        #expect(shortWidth > emptyWidth)

        editor.setMarkedText(
            "ceshiwenzi", selectedRange: NSRange(location: 10, length: 0),
            replacementRange: currentSelection)
        let longWidth = editor.bounds.width
        #expect(longWidth > shortWidth)

        editor.setMarkedText(
            "ceshi", selectedRange: NSRange(location: 5, length: 0), replacementRange: currentSelection)
        #expect(abs(editor.bounds.width - shortWidth) < 0.01)

        editor.setMarkedText("", selectedRange: NSRange(location: 0, length: 0), replacementRange: currentSelection)
        #expect(editor.string.isEmpty)
        #expect(abs(editor.bounds.width - emptyWidth) < 0.01)

        editor.setMarkedText(
            "ceshi", selectedRange: NSRange(location: 5, length: 0), replacementRange: currentSelection)
        editor.insertText("字", replacementRange: currentSelection)
        #expect(!editor.hasMarkedText())
        #expect(editor.string == "字")
        #expect(editor.bounds.width < shortWidth)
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
        editor.setMarkedText(
            "ceshi", selectedRange: NSRange(location: 5, length: 0),
            replacementRange: NSRange(location: 0, length: 2))
        #expect(editor.hasMarkedText())
        #expect(editor.string == "ceshi")
        #expect(!markup.canUndo)
        markup.stepHistory(redo: false)
        #expect(editor.hasMarkedText())
        markup.finishText()
        #expect(markup.history.annotations.first?.text?.content == "原文")
    }

    @Test(arguments: ["8", "144", "145", "7", "", "8.5", "１４４"])
    func fontSizeAcceptsOnlyWholeNumbersInRange(_ draft: String) {
        let range = Annotation.Kind.text.widthRange
        var field = NumberInputDraft(value: 24, minimum: Decimal(range.lowerBound), maximum: Decimal(range.upperBound))
        var accepted: Decimal?
        if field.edit(draft), case .value(let value) = field.validate(.confirmation) { accepted = value }
        #expect(accepted == ["8": 8, "144": 144, "１４４": 144][draft])
    }
}
