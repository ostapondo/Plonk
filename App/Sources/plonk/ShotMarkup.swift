import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Per-canvas marks and selection. Tool defaults and temporary styles belong to the capture session.
@MainActor
final class ShotMarkup: ObservableObject {
    private enum TextEditing {
        case none
        case selected(UUID)
        case editing(Annotation)
        case resizing(Annotation)
    }

    @Published var history: AnnotationHistory
    @Published private var textEditing: TextEditing = .none
    let mosaicSource: ShotMosaicSource?
    var onChange: (() -> Void)?
    private var lastUndoAvailability = (false, false)

    private(set) lazy var input: ShotTextInput = {
        let input = ShotTextInput()
        input.onEscape = { [weak self] in self?.finishText() }
        input.onStepHistory = { [weak self] redo in self?.stepHistory(redo: redo) }
        input.onChange = { [weak self] in
            guard let self, lastUndoAvailability != (canUndo, canRedo) else { return }
            objectWillChange.send()
            markupChanged()
        }
        return input
    }()

    init(history: AnnotationHistory = .init(), textDraft: ShotTextDraft? = nil, mosaicSource: ShotMosaicSource? = nil) {
        self.history = history
        self.mosaicSource = mosaicSource
        if let textDraft {
            textEditing = .editing(textDraft.mark)
            input.begin(textDraft.mark, caretAt: nil, selection: textDraft.selection)
        }
    }

    var selectedText: UUID? {
        switch textEditing {
        case .selected(let id): id
        case .resizing(let mark): mark.id
        case .none, .editing: nil
        }
    }

    var draft: Annotation? {
        if case .editing(let mark) = textEditing { return mark }
        return nil
    }

    var visibleMarks: [Annotation] {
        switch textEditing {
        case .editing(let mark): history.annotations.filter { $0.id != mark.id }
        case .resizing(let mark): history.annotations.map { $0.id == mark.id ? mark : $0 }
        case .none, .selected: history.annotations
        }
    }

    var canUndo: Bool { !input.hasMarkedText && (history.canUndo || hasPendingTextChange) }
    var canRedo: Bool { !input.hasMarkedText && history.canRedo && !hasPendingTextChange }

    var textDraft: ShotTextDraft? {
        guard let mark = pendingText, let selection = input.committedSelection else { return nil }
        return ShotTextDraft(mark: mark, selection: selection)
    }

    private func committedText(_ id: UUID) -> Annotation? { history.annotations.first { $0.id == id } }

    private var activeTextStyle: AnnotationStyle? {
        switch textEditing {
        case .editing(let mark), .resizing(let mark): mark.textStyle
        case .selected(let id): committedText(id)?.textStyle
        case .none: nil
        }
    }

    private var pendingText: Annotation? {
        guard var mark = draft, let content = input.committedContent else { return nil }
        mark.text?.content = content
        return mark
    }

    private var hasPendingTextChange: Bool {
        if case .resizing(let mark) = textEditing { return mark != committedText(mark.id) }
        guard let mark = pendingText else { return false }
        let updated = mark.text?.hasVisibleContent == true ? mark : nil
        return updated != committedText(mark.id)
    }

    func textStyle(_ session: ShotAnnotationState) -> Binding<AnnotationStyle> {
        Binding(
            get: { self.activeTextStyle ?? session.styles.text },
            set: { self.updateTextStyle($0, in: session) }
        )
    }

    private func updateTextStyle(_ style: AnnotationStyle, in session: ShotAnnotationState) {
        let previous = activeTextStyle ?? session.styles.text
        guard style != previous else { return }
        var nextTextStyle = session.styles.text
        if style.color != previous.color { nextTextStyle.color = style.color }
        if style.width != previous.width { nextTextStyle.width = style.width }
        if nextTextStyle != session.styles.text { session.styles.text = nextTextStyle }

        switch textEditing {
        case .editing(var mark):
            mark.textStyle = style
            textEditing = .editing(mark)
            input.updateStyle(mark)
        case .resizing(var mark):
            mark.textStyle = style
            textEditing = .resizing(mark)
        case .selected(let id):
            guard var mark = committedText(id) else { return }
            mark.textStyle = style
            history.commitText(mark)
        case .none:
            return
        }
        markupChanged()
    }

    func textSizeEditingChanged(_ editing: Bool) {
        if editing {
            if case .selected(let id) = textEditing, let mark = committedText(id) {
                textEditing = .resizing(mark)
            }
        } else {
            finishTextResize()
        }
    }

    private func finishTextResize() {
        guard case .resizing(let mark) = textEditing else { return }
        if committedText(mark.id) != nil {
            history.commitText(mark)
            textEditing = .selected(mark.id)
        } else {
            textEditing = .none
        }
        markupChanged()
    }

    func editCursor(at point: CGPoint, image: CGRect, clip: CGRect, viewport: CGRect) -> NSCursor? {
        guard clip.contains(point) else { return nil }
        let local = CGPoint(x: point.x - image.minX, y: point.y - image.minY)
        if let cursor = history.selectedHandle(at: local, size: image.size, viewport: viewport)?.cursor() { return cursor }
        if let selectedText, let mark = committedText(selectedText), mark.textBounds(in: image).contains(point) {
            return .openHand
        }
        return nil
    }

    func beginAnnotationEdit(at point: CGPoint, image: CGRect, clip: CGRect, viewport: CGRect,
                             tool: Annotation.Kind?) -> Bool {
        guard clip.contains(point) else { return false }
        let local = CGPoint(x: point.x - image.minX, y: point.y - image.minY)
        guard history.beginEdit(at: local, size: image.size, viewport: viewport, allowsTextMove: tool == .text) else {
            return false
        }
        if let id = history.movingTextID {
            textEditing = .selected(id)
            NSCursor.closedHand.set()
        } else {
            deselectText()
            history.shapeEditTarget?.cursor(dragging: true)?.set()
        }
        return true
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
            if count >= 2 { beginText(hit, caretAt: point) }
            else { textEditing = .selected(hit.id) }
        } else {
            let mark = Annotation.text(at: ImageFit.unitPoint(point, in: image), style: session.styles.text,
                                       captureWidth: captureWidth)
            beginText(mark, caretAt: nil)
        }
        markupChanged()
        return true
    }

    private func beginText(_ mark: Annotation, caretAt point: CGPoint?) {
        textEditing = .editing(mark)
        input.begin(mark, caretAt: point)
    }

    func finishText() {
        finishTextResize()
        guard let mark = pendingText else { return }
        input.finish()
        textEditing = history.commitText(mark).map(TextEditing.selected) ?? .none
        markupChanged()
    }

    func deselectText() {
        guard selectedText != nil else { return }
        finishTextResize()
        textEditing = .none
        markupChanged()
    }

    func selectTool(_ tool: Annotation.Kind?, in session: ShotAnnotationState) {
        finishText()
        deselectText()
        history.deselectShape()
        history.finishHighlightStyleEditing()
        session.tool = tool
    }

    func stepHistory(redo: Bool) {
        guard redo ? canRedo : canUndo else { return }
        finishText()
        if redo { history.redo() } else { history.undo() }
        if let selectedText, committedText(selectedText) == nil { textEditing = .none }
        markupChanged()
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

    func markupChanged() {
        lastUndoAvailability = (canUndo, canRedo)
        onChange?()
    }
}
