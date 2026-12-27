import AppKit
import Carbon.HIToolbox
import SwiftUI
import Testing

@testable import plonk

@MainActor
struct QuickShotTextInputTests {
    @Test(arguments: [false, true])
    func toolbarActivationRoutesTypingAndEscapeToTheRightResponder(fixed: Bool) throws {
        let state = ShotAnnotationState(defaults: .init())
        let window = try makeWindow(fixed: fixed, annotation: state)
        let canvas = window.canvas
        let button = try #require(
            canvas.controls.toolbar.subviews.compactMap { $0 as? QuickShotButton }.first {
                $0.accessibilityLabel() == String(localized: .toolText)
            })
        let escape = try key("\u{1b}", code: kVK_Escape, window: window)
        var cancellations = 0
        canvas.onCancel = { cancellations += 1 }

        button.performClick(nil)
        #expect(button.image?.size == CGSize(width: 24, height: 24))
        #expect(button.image?.isTemplate == true)
        #expect(state.tool == .text)
        window.sendEvent(escape)
        #expect(cancellations == 1)
        let image = try #require(fixed ? canvas.markup.frame : canvas.regionFrame)
        let point = CGPoint(x: image.midX, y: image.midY)
        #expect(canvas.hitTest(canvas.convert(point, to: canvas.superview)) === canvas)
        for type: NSEvent.EventType in [.leftMouseDown, .leftMouseUp] {
            let click = try mouse(type, at: point, in: canvas, window: window)
            if type == .leftMouseDown { canvas.mouseDown(with: click) } else { canvas.mouseUp(with: click) }
        }
        let editor = try #require(window.firstResponder as? NSTextView)
        let draftPoint = CGPoint(x: point.x + 2, y: point.y + 2)
        #expect(canvas.hitTest(canvas.convert(draftPoint, to: canvas.superview)) === editor)
        #expect(window.shortcut(for: escape) == nil)
        let copyColor = try key("c", code: kVK_ANSI_C, window: window)
        #expect(window.shortcut(for: copyColor) == nil)
        window.sendEvent(copyColor)
        #expect(editor.string == "c")
        #expect(canvas.marks.canUndo)
        let refresh = canvas.marks.onChange
        var canvasRefreshes = 0
        canvas.marks.onChange = {
            canvasRefreshes += 1
            refresh?()
        }

        let singleLine = ShotTextLayout("c", style: state.styles.text).size
        let firstLineSize = editor.bounds.size
        #expect(abs(firstLineSize.width - (singleLine.width + 2)) < 0.01)
        window.sendEvent(try key("\r", code: kVK_Return, window: window))
        #expect(window.firstResponder === editor)
        #expect(editor.string == "c\n")
        #expect(editor.bounds.height > firstLineSize.height)
        #expect(abs(editor.bounds.width - firstLineSize.width) < 0.01)

        window.sendEvent(try key("w", code: kVK_ANSI_W, window: window))
        #expect(editor.string == "c\nw")
        let twoLines = ShotTextLayout("c\nw", style: state.styles.text).size
        #expect(abs(editor.bounds.height - twoLines.height) < 0.01)
        #expect(editor.bounds.width > firstLineSize.width)
        #expect(abs(editor.bounds.width - (twoLines.width + 2)) < 0.01)
        window.sendEvent(try key("\u{7f}", code: kVK_Delete, window: window))
        #expect(editor.string == "c\n")
        #expect(abs(editor.bounds.width - firstLineSize.width) < 0.01)
        window.sendEvent(try key("w", code: kVK_ANSI_W, window: window))
        #expect(canvasRefreshes == 0)
        #expect(editor.string == "c\nw")
        window.sendEvent(escape)
        #expect(cancellations == 1)
        #expect(canvas.marks.draft == nil)
        #expect(window.firstResponder === canvas)
        let committed = try #require(canvas.marks.history.annotations.first)
        #expect(committed.text?.content == "c\nw")
        #expect(canvas.marks.selectedText == committed.id)

        let destination = CGPoint(x: draftPoint.x + 48, y: draftPoint.y + 24)
        canvas.mouseDown(with: try mouse(.leftMouseDown, at: draftPoint, in: canvas, window: window))
        canvas.mouseDragged(with: try mouse(.leftMouseDragged, at: destination, in: canvas, window: window))
        #expect(canvas.marks.interaction.live?.id == committed.id)
        #expect(canvas.marks.history.annotations == [committed])
        canvas.mouseUp(with: try mouse(.leftMouseUp, at: destination, in: canvas, window: window))
        let moved = try #require(canvas.marks.history.annotations.first)
        let after = moved.textBounds(in: canvas.markup.frame).origin
        let before = committed.textBounds(in: canvas.markup.frame).origin
        #expect(abs(after.x - before.x - 48) < 0.001 && abs(after.y - before.y - 24) < 0.001)
        #expect(canvas.marks.selectedText == moved.id)
        canvas.handle(.undo)
        #expect(canvas.marks.history.annotations == [committed])
        window.sendEvent(escape)
        #expect(cancellations == 2)

        #expect(canvas.handleTextClick(at: draftPoint, count: 2))
        let reopened = try #require(window.firstResponder as? NSTextView)
        reopened.setSelectedRange(NSRange(location: 0, length: reopened.string.utf16.count))
        window.sendEvent(try key("x", code: kVK_ANSI_X, window: window))
        window.sendEvent(escape)
        #expect(cancellations == 2)
        #expect(canvas.marks.draft == nil)
        #expect(canvas.marks.history.annotations.map(\.id) == [committed.id])
        #expect(canvas.marks.history.annotations.first?.text?.content == "x")
    }

    @Test(arguments: [false, true])
    func undoWhileTypingStepsThroughWholeTextAnnotations(useShortcut: Bool) throws {
        let window = try makeWindow(fixed: false, annotation: ShotAnnotationState(defaults: .init()))
        let canvas = window.canvas
        let marks = canvas.marks
        let buttons = canvas.controls.toolbar.subviews.compactMap { $0 as? QuickShotButton }
        func button(_ title: LocalizedStringResource) throws -> QuickShotButton {
            try #require(buttons.first { $0.accessibilityLabel() == String(localized: title) })
        }
        try button(.toolText).performClick(nil)
        let undo = try button(.shotEditorUndo)
        let redo = try button(.shotEditorRedo)
        let image = try #require(canvas.regionFrame)
        let firstPoint = CGPoint(x: image.minX + 25, y: image.minY + 25)
        let secondPoint = CGPoint(x: image.minX + 25, y: image.midY)

        func typeChunks(_ chunks: [String], at point: CGPoint) throws -> NSTextView {
            #expect(canvas.handleTextClick(at: point, count: 1))
            let editor = try #require(window.firstResponder as? NSTextView)
            for chunk in chunks {
                editor.insertText(chunk, replacementRange: NSRange(location: NSNotFound, length: 0))
                editor.breakUndoCoalescing()
            }
            #expect(editor.string == chunks.joined())
            return editor
        }

        _ = try typeChunks(["111", "222", "333"], at: firstPoint)
        let secondEditor = try typeChunks(["44", "55"], at: secondPoint)
        let firstMark = try #require(marks.history.annotations.first)
        #expect(firstMark.text?.content == "111222333")
        #expect(undo.isEnabled)
        if useShortcut {
            let shortcut = try key("z", code: kVK_ANSI_Z, window: window, flags: .command)
            #expect(secondEditor.performKeyEquivalent(with: shortcut))
        } else {
            undo.performClick(nil)
        }
        #expect(marks.draft == nil)
        #expect(marks.preview.resolved() == [firstMark])
        #expect(window.firstResponder === canvas)

        undo.performClick(nil)
        #expect(marks.preview.resolved().isEmpty)
        #expect(!undo.isEnabled)
        #expect(redo.isEnabled)
        redo.performClick(nil)
        #expect(marks.preview.resolved() == [firstMark])
        let emptyEditor = try typeChunks([" "], at: secondPoint)
        #expect(redo.isEnabled)
        if useShortcut {
            let shortcut = try key("Z", code: kVK_ANSI_Z, window: window, flags: [.command, .shift])
            #expect(emptyEditor.performKeyEquivalent(with: shortcut))
        } else {
            redo.performClick(nil)
        }
        #expect(marks.draft == nil)
        #expect(marks.preview.resolved().compactMap { $0.text?.content } == ["111222333", "4455"])
    }

    @Test(arguments: ["", " \n"])
    func endingAnEditAfterClearingExistingTextDeletesTheAnnotation(replacement: String) throws {
        let state = ShotAnnotationState(defaults: .init(text: .init(width: 30, color: .blue)))
        let window = try makeWindow(fixed: false, annotation: state)
        let canvas = window.canvas
        let marks = canvas.marks
        let region = try #require(canvas.regionFrame)
        let anchor = CGPoint(x: region.minX + 40, y: region.minY + 30)
        let arrow = try #require(
            canvas.controls.toolbar.subviews.compactMap { $0 as? QuickShotButton }.first {
                $0.accessibilityLabel() == String(localized: Annotation.Kind.arrow.title)
            })

        state.tool = .text
        #expect(canvas.handleTextClick(at: anchor, count: 1))
        let editor = try #require(window.firstResponder as? NSTextView)
        editor.insertText("Original text", replacementRange: NSRange(location: NSNotFound, length: 0))
        arrow.performClick(nil)
        let original = try #require(marks.history.annotations.first)
        marks.interaction.commitText(.text(at: .zero, content: "Later", style: state.styles.text, captureWidth: 900))
        marks.stepHistory(redo: false)

        #expect(canvas.handleTextClick(at: anchor, count: 2))
        let reopened = try #require(window.firstResponder as? NSTextView)
        #expect(marks.canRedo)
        reopened.selectAll(nil)
        reopened.delete(nil)
        #expect(reopened.string.isEmpty)
        if !replacement.isEmpty {
            reopened.insertText(replacement, replacementRange: NSRange(location: NSNotFound, length: 0))
        }
        #expect(!marks.canRedo)
        #expect(marks.draft?.id == original.id)

        arrow.performClick(nil)

        #expect(marks.draft == nil)
        #expect(marks.selectedText == nil)
        #expect(marks.preview.resolved().isEmpty)
        #expect(window.firstResponder === canvas)
        marks.stepHistory(redo: false)
        #expect(marks.preview.resolved() == [original])
        marks.stepHistory(redo: true)
        #expect(marks.preview.resolved().isEmpty)
        #expect(!marks.canRedo)
    }

    enum HandoffSource {
        case newText, existingText, composingText
    }

    @Test(arguments: [HandoffSource.newText, .existingText, .composingText])
    func openingTheEditorKeepsTheRegionTextInProgress(source: HandoffSource) throws {
        let reediting = source == .existingText
        let state = ShotAnnotationState(defaults: .init())
        let window = try makeWindow(fixed: false, annotation: state)
        let canvas = window.canvas
        state.tool = .text
        let region = try #require(canvas.regionFrame)
        let anchor = CGPoint(x: region.minX + 45, y: region.minY + 30)
        #expect(canvas.handleTextClick(at: anchor, count: 1))
        if reediting {
            let original = try #require(window.firstResponder as? NSTextView)
            original.insertText("Original", replacementRange: NSRange(location: NSNotFound, length: 0))
            canvas.marks.finishText()
            #expect(canvas.handleTextClick(at: anchor, count: 2))
        }
        let editor = try #require(window.firstResponder as? NSTextView)
        editor.insertText("AB\nCD", replacementRange: NSRange(location: 0, length: editor.string.utf16.count))
        let selection = NSRange(location: 4, length: reediting ? 1 : 0)
        editor.setSelectedRange(selection)
        canvas.marks.textStyle(state).wrappedValue = .init(width: 36, color: .green)
        if source == .composingText {
            editor.setMarkedText("pinyin", selectedRange: NSRange(location: 6, length: 0), replacementRange: selection)
            #expect(editor.hasMarkedText())
        }
        let open = try #require(
            canvas.controls.toolbar.subviews.compactMap { $0 as? QuickShotButton }.first {
                $0.accessibilityLabel() == String(localized: .shotAfterEditor)
            })
        var handoff: ShotCrop?
        canvas.onOutput = { _, crop in handoff = crop }

        open.performClick(nil)

        let crop = try #require(handoff)
        #expect(crop.history.annotations.compactMap { $0.text?.content } == (reediting ? ["Original"] : []))
        let draft = try #require(crop.textDraft)
        #expect(draft.mark.text?.content == "AB\nCD")
        #expect(draft.mark.textStyle == .init(width: 36, color: .green))
        #expect(abs(draft.mark.textOrigin(in: crop.image.size).x - 45) < 0.001)
        #expect(abs(draft.mark.textOrigin(in: crop.image.size).y - 30) < 0.001)
        #expect(draft.selection == selection)

        let destination = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 800, height: 600),
            styleMask: [.titled, .closable], backing: .buffered, defer: false)
        destination.contentViewController = NSHostingController(
            rootView: ShotEditorView(
                model: AppModel(), image: crop.image, history: crop.history, annotation: state,
                mosaicSource: crop.mosaicSource, textDraft: draft, defaultFolder: "", onFinish: { _, _ in }
            ))
        destination.contentView?.layoutSubtreeIfNeeded()
        let resumed = try #require(destination.firstResponder as? NSTextView)
        #expect(destination.initialFirstResponder === resumed)
        #expect(!resumed.isFieldEditor)
        #expect(resumed.string == "AB\nCD")
        #expect(resumed.selectedRange() == selection)
        destination.sendEvent(try key("x", code: kVK_ANSI_X, window: destination))
        #expect(resumed.string == (reediting ? "AB\nCx" : "AB\nCxD"))
    }

    private func makeWindow(fixed: Bool, annotation: ShotAnnotationState) throws -> QuickShotWindow {
        _ = NSApplication.shared
        let frame = CGRect(x: 0, y: 0, width: 900, height: 650)
        let context = try #require(
            CGContext(
                data: nil, width: 900, height: 650, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let bitmap = ShotBitmap(image: try #require(context.makeImage()), displaySize: frame.size)
        let window = QuickShotWindow(
            frame: frame, visibleFrame: frame, bitmap: bitmap,
            previewFrame: fixed ? frame : nil, model: AppModel(), annotation: annotation)
        window.makeFirstResponder(window.canvas)
        if !fixed { window.canvas.select(CGRect(x: 200, y: 120, width: 380, height: 250)) }
        return window
    }

    private func mouse(_ type: NSEvent.EventType, at point: CGPoint, in canvas: NSView, window: NSWindow) throws
        -> NSEvent
    {
        try #require(
            NSEvent.mouseEvent(
                with: type, location: canvas.convert(point, to: nil), modifierFlags: [],
                timestamp: 0, windowNumber: window.windowNumber, context: nil,
                eventNumber: 0, clickCount: 1, pressure: 1))
    }

    private func key(_ characters: String, code: Int, window: NSWindow, flags: NSEvent.ModifierFlags = []) throws
        -> NSEvent
    {
        try #require(
            NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
                windowNumber: window.windowNumber, context: nil, characters: characters,
                charactersIgnoringModifiers: characters, isARepeat: false, keyCode: UInt16(code)))
    }
}
