import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Per-canvas marks and selection. Tool defaults and temporary styles belong to the capture session.
@MainActor
final class ShotMarkup: ObservableObject {
    @Published var history: AnnotationHistory
    @Published private(set) var selectedText: UUID?
    @Published private(set) var draft: Annotation?
    @Published private var resizedText: Annotation?
    var onTextChange: (() -> Void)?
    private var lastUndoAvailability = (false, false)

    private(set) lazy var input: ShotTextInput = {
        let input = ShotTextInput()
        input.onEscape = { [weak self] in self?.finishText() }
        input.onStepHistory = { [weak self] redo in self?.stepHistory(redo: redo) }
        input.onChange = { [weak self] in
            guard let self, lastUndoAvailability != (canUndo, canRedo) else { return }
            textChanged()
        }
        return input
    }()

    init(history: AnnotationHistory = .init(), textDraft: ShotTextDraft? = nil) {
        self.history = history
        if let textDraft {
            let mark = textDraft.mark
            selectedText = history.annotations.first { $0.id == mark.id }?.id
            draft = mark
            input.begin(mark, caretAt: nil, selection: textDraft.selection)
        }
    }

    var visibleMarks: [Annotation] {
        if let draft { return history.annotations.filter { $0.id != draft.id } }
        if let resizedText { return history.annotations.map { $0.id == resizedText.id ? resizedText : $0 } }
        return history.annotations
    }

    var canUndo: Bool { !input.hasMarkedText && (history.canUndo || hasPendingTextChange) }
    var canRedo: Bool { !input.hasMarkedText && history.canRedo && !hasPendingTextChange }

    var textDraft: ShotTextDraft? {
        guard let mark = pendingText, let selection = input.committedSelection else { return nil }
        return ShotTextDraft(mark: mark, selection: selection)
    }

    private var selectedMark: Annotation? { history.annotations.first { $0.id == selectedText } }
    private var activeTextStyle: AnnotationStyle? { draft?.textStyle ?? resizedText?.textStyle ?? selectedMark?.textStyle }

    private var pendingText: Annotation? {
        guard var mark = draft, let content = input.committedContent else { return nil }
        mark.text?.content = content
        return mark
    }

    private var hasPendingTextChange: Bool {
        if let resizedText { return resizedText != selectedMark }
        guard let mark = pendingText else { return false }
        let updated = mark.text?.hasVisibleContent == true ? mark : nil
        return updated != selectedMark
    }

    func textStyle(_ session: ShotAnnotationState) -> Binding<AnnotationStyle> {
        Binding(
            get: { self.activeTextStyle ?? session.styles.text },
            set: { style in
                let previous = self.activeTextStyle ?? session.styles.text
                guard style != previous else { return }
                var nextTextStyle = session.styles.text
                if style.color != previous.color { nextTextStyle.color = style.color }
                if style.width != previous.width { nextTextStyle.width = style.width }
                if nextTextStyle != session.styles.text { session.styles.text = nextTextStyle }

                if self.draft != nil {
                    self.updateDraftStyle(style)
                } else if var mark = self.selectedMark {
                    mark.textStyle = style
                    if self.resizedText?.id == mark.id { self.resizedText = mark }
                    else { self.history.commitText(mark) }
                    self.textChanged()
                }
            }
        )
    }

    private func updateDraftStyle(_ style: AnnotationStyle) {
        guard var mark = draft, mark.textStyle != style else { return }
        mark.textStyle = style
        draft = mark
        input.updateStyle(mark)
        textChanged()
    }

    func textSizeEditingChanged(_ editing: Bool) {
        if editing {
            resizedText = draft == nil ? selectedMark : nil
        } else {
            finishTextResize()
            restoreInputFocus()
        }
    }

    private func finishTextResize() {
        guard let mark = resizedText else { return }
        resizedText = nil
        if mark.id == selectedMark?.id { history.commitText(mark) }
        textChanged()
    }

    @discardableResult
    func clickText(at point: CGPoint, count: Int, image: CGRect, clip: CGRect,
                   captureWidth: CGFloat, session: ShotAnnotationState) -> Bool {
        guard clip.contains(point) else { return false }
        finishText()
        let hit = history.text(at: point, in: image, clippedTo: clip)
        guard session.tool == .text || hit != nil else { return false }
        if session.tool != .text { session.tool = .text }
        if let hit {
            selectedText = hit.id
            if count >= 2 { beginText(hit, caretAt: point) }
        } else {
            selectedText = nil
            let mark = Annotation.text(at: ImageFit.unitPoint(point, in: image), style: session.styles.text,
                                       captureWidth: captureWidth)
            beginText(mark, caretAt: nil)
        }
        textChanged()
        return true
    }

    private func beginText(_ mark: Annotation, caretAt point: CGPoint?) {
        draft = mark
        input.begin(mark, caretAt: point)
    }

    func finishText() {
        finishTextResize()
        guard let mark = pendingText else { return }
        input.finish()
        selectedText = history.commitText(mark)
        draft = nil
        textChanged()
    }

    func deselectText() {
        guard selectedText != nil else { return }
        selectedText = nil
        textChanged()
    }

    func restoreInputFocus() {
        if draft != nil {
            input.focus()
        } else if let canvas = input.canvas {
            canvas.window?.makeFirstResponder(canvas)
        }
    }

    func stepHistory(redo: Bool) {
        guard redo ? canRedo : canUndo else { return }
        finishText()
        if redo { history.redo() } else { history.undo() }
        if selectedMark == nil { selectedText = nil }
        textChanged()
    }

    func deleteSelection(with event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection([.command, .shift, .option, .control])
        guard modifiers.isEmpty, [kVK_Delete, kVK_ForwardDelete].contains(Int(event.keyCode)),
              draft == nil else { return false }
        finishTextResize()
        if let selectedText {
            history.deleteText(id: selectedText)
            deselectText()
        }
        return true
    }

    private func textChanged() {
        lastUndoAvailability = (canUndo, canRedo)
        objectWillChange.send()
        onTextChange?()
    }
}
