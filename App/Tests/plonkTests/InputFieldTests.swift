import AppKit
import Testing
@testable import plonk

@MainActor
@Suite(.serialized)
struct InputFieldTests {
    @Test func invalidEditsKeepTextAndSelectionAndUnitsStayOutOfTheEditor() throws {
        let (window, field, editor) = try makeField(unit: "pt")
        defer { window.makeFirstResponder(nil) }
        let selected = editor.selectedRange()
        var changes: [String] = []
        field.onEvent = { if case .changed(let value) = $0 { changes.append(value) } }

        for text in ["12px", "-12", "1.2.3"] {
            editor.insertText(text, replacementRange: selected)
            #expect(editor.string == "12")
            #expect(editor.selectedRange() == selected)
        }

        editor.insertText("００１２", replacementRange: selected)
        #expect(editor.string == "0012")
        #expect(changes == ["0012"])
        #expect(field.accessibilityLabel() == "Width")
        #expect(field.accessibilityValue() == "0012 pt")
        editor.setSelectedRange(NSRange(location: 0, length: 4))
        #expect(editor.selectedRange() == NSRange(location: 0, length: 4))
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        #expect(editor.writeSelection(to: board, types: editor.writablePasteboardTypes))
        #expect(board.string(forType: .string) == "0012")
    }

    @Test func markedTextIsDeliveredOnlyAfterConfirmationAndReturnStaysIndependent() throws {
        let (window, field, editor) = try makeField()
        defer { window.makeFirstResponder(nil) }
        var events: [InputField.Event] = []
        field.onEvent = { events.append($0) }
        editor.setMarkedText("composition", selectedRange: NSRange(location: 0, length: 0),
                             replacementRange: editor.selectedRange())
        #expect(events == [.compositionStarted])
        #expect(!field.control(field, textView: editor, doCommandBy: #selector(NSResponder.insertNewline(_:))))
        editor.insertText("２０", replacementRange: editor.markedRange())
        #expect(events == [.compositionStarted, .changed("20")])
        #expect(editor.string == "20")
        editor.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        #expect(events == [.compositionStarted, .changed("20"), .confirmed])
    }

    @Test func pastingANewlineDoesNotTurnItIntoAValidNumber() throws {
        let (window, _, editor) = try makeField()
        defer { window.makeFirstResponder(nil) }
        let selected = editor.selectedRange()
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        board.setString("20\n", forType: .string)

        #expect(!editor.readSelection(from: board))
        #expect(editor.string == "12")
        #expect(editor.selectedRange() == selected)
        board.setString("２０", forType: .string)
        #expect(editor.readSelection(from: board))
        #expect(editor.string == "20")
    }

    @Test func invalidCompositionRestoresTheSelectionAndWindowBlurIsReported() throws {
        let (window, field, editor) = try makeField()
        defer { window.makeFirstResponder(nil) }
        var events: [InputField.Event] = []
        field.onEvent = { events.append($0) }
        let selected = editor.selectedRange()
        editor.setMarkedText("x", selectedRange: NSRange(location: 1, length: 0), replacementRange: selected)
        editor.insertText("字", replacementRange: editor.markedRange())
        #expect(editor.string == "12")
        #expect(editor.selectedRange() == selected)
        #expect(events == [.compositionStarted])
        NotificationCenter.default.post(name: NSWindow.didResignKeyNotification, object: window)
        #expect(events == [.compositionStarted, .blurred])
    }

    @Test func returnInTheLayoutEditorConfirmsTheFieldBeforeItsDefaultButton() throws {
        let window = EditorWindow(contentRect: NSRect(x: 0, y: 0, width: 240, height: 120),
                                  styleMask: [.borderless], backing: .buffered, defer: false)
        let (_, field, editor) = try makeField(in: window)
        defer { window.makeFirstResponder(nil) }
        var events: [InputField.Event] = []
        field.onEvent = { events.append($0) }
        let save = NSButton(title: "Save", target: nil, action: nil)
        save.frame = NSRect(x: 110, y: 10, width: 70, height: 24)
        window.contentView?.addSubview(save)
        window.defaultButtonCell = save.cell as? NSButtonCell
        let event = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                                                 windowNumber: window.windowNumber, context: nil,
                                                 characters: "\r", charactersIgnoringModifiers: "\r",
                                                 isARepeat: false, keyCode: 36))

        if !window.performKeyEquivalent(with: event) { editor.keyDown(with: event) }
        #expect(events == [.confirmed])
        #expect(window.firstResponder === editor)
    }

    private func makeField(unit: String? = nil, in existingWindow: NSWindow? = nil) throws
        -> (NSWindow, InputField, InputFieldEditor) {
        let window = existingWindow ?? NSWindow(contentRect: NSRect(x: 0, y: 0, width: 240, height: 120),
                                                styleMask: [.titled], backing: .buffered, defer: false)
        let field = InputField()
        field.frame = NSRect(x: 10, y: 10, width: 80, height: 24)
        field.configure(text: "12", title: "Width", unit: unit, revision: 0)
        field.normalize = NumberInputDraft.normalized
        window.contentView?.addSubview(field)
        field.selectText(nil)
        return (window, field, try #require(field.currentEditor() as? InputFieldEditor))
    }
}
