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
    @Published private var stepPreview: Annotation?
    private var stepGesture: ShotStepGesture?
    var isTrackingStep: Bool { stepGesture != nil }
    var onTextChange: (() -> Void)?
    private var lastUndoAvailability = (false, false)
    private(set) lazy var input: ShotTextInput = {
        let input = ShotTextInput()
        input.onEscape = { [weak self] in self?.finishText() }
        input.onStepHistory = { [weak self] redo in self?.stepHistory(redo: redo) }
        input.onChange = { [weak self] in
            guard let self, lastUndoAvailability != (canUndo, canRedo) else { return }
            objectWillChange.send()
            textChanged()
        }
        return input
    }()

    init(history: AnnotationHistory = .init(), textDraft: ShotTextDraft? = nil) {
        self.history = history
        if let textDraft {
            textEditing = .editing(textDraft.mark)
            input.begin(textDraft.mark, caretAt: nil, selection: textDraft.selection)
        }
    }

    var selectedMark: UUID? {
        switch textEditing {
        case .selected(let id): id
        case .resizing(let mark): mark.id
        case .none, .editing: nil
        }
    }

    var selectedText: UUID? {
        selectedMark.flatMap { committedMark($0)?.kind == .text ? $0 : nil }
    }

    var draft: Annotation? {
        if case .editing(let mark) = textEditing { return mark }
        return nil
    }

    var visibleMarks: [Annotation] {
        switch textEditing {
        case .editing(let mark) where mark.kind == .text: history.annotations.filter { $0.id != mark.id }
        case .resizing(let mark): history.annotations.map { $0.id == mark.id ? mark : $0 }
        case .selected where stepPreview != nil:
            history.annotations.map { $0.id == stepPreview?.id ? stepPreview ?? $0 : $0 }
        case .none, .selected, .editing: history.annotations
        }
    }

    var canUndo: Bool { !input.hasMarkedText && (history.canUndo || hasPendingTextChange) }
    var canRedo: Bool { !input.hasMarkedText && history.canRedo && !hasPendingTextChange }

    var textDraft: ShotTextDraft? {
        guard let mark = pendingText, let selection = input.committedSelection else { return nil }
        return ShotTextDraft(mark: mark, selection: selection)
    }

    private func committedMark(_ id: UUID) -> Annotation? { history.annotations.first { $0.id == id } }

    private var activeTextStyle: AnnotationStyle? {
        switch textEditing {
        case .editing(let mark), .resizing(let mark): mark.textStyle
        case .selected(let id): committedMark(id)?.textStyle
        case .none: nil
        }
    }

    private var pendingText: Annotation? {
        guard var mark = draft, let content = input.committedContent else { return nil }
        mark.draftContent = content
        return mark
    }

    private var hasPendingTextChange: Bool {
        if case .resizing(let mark) = textEditing { return mark != committedMark(mark.id) }
        guard let mark = pendingText else { return false }
        return mark.committedDraft != committedMark(mark.id)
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
            guard var mark = committedMark(id) else { return }
            mark.textStyle = style
            history.commitText(mark)
        case .none:
            return
        }
        textChanged()
    }

    func textSizeEditingChanged(_ editing: Bool) {
        if editing {
            if case .selected(let id) = textEditing, let mark = committedMark(id) {
                textEditing = .resizing(mark)
            }
        } else {
            finishTextResize()
        }
    }

    private func finishTextResize() {
        guard case .resizing(let mark) = textEditing else { return }
        if committedMark(mark.id) != nil {
            history.commitText(mark)
            textEditing = .selected(mark.id)
        } else {
            textEditing = .none
        }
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
            if count >= 2 { beginText(hit, caretAt: point) }
            else { textEditing = .selected(hit.id) }
        } else {
            let mark = Annotation.text(at: ImageFit.unitPoint(point, in: image), style: session.styles.text,
                                       captureWidth: captureWidth)
            beginText(mark, caretAt: nil)
        }
        textChanged()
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
        textChanged()
    }

    func deselect() {
        guard selectedMark != nil else { return }
        finishTextResize()
        textEditing = .none
        textChanged()
    }

    func stepColor(_ session: ShotAnnotationState) -> Binding<AnnotationColor> {
        Binding(get: {
            let mark = self.draft ?? self.selectedMark.flatMap(self.committedMark)
            guard let mark, mark.step != nil else { return session.stepColor }
            return AnnotationColor.allCases[mark.colorIndex]
        }, set: { self.applyStepColor($0, in: session) })
    }

    private func applyStepColor(_ color: AnnotationColor, in session: ShotAnnotationState) {
        finishText()
        session.stepColor = color
        guard let selectedMark, var mark = committedMark(selectedMark), mark.step != nil else { return }
        mark.colorIndex = color.index
        history.commitMark(mark)
        textChanged()
    }

    func beginStep(at point: CGPoint, count: Int, image: CGRect, clip: CGRect, captureWidth: CGFloat,
                   session: ShotAnnotationState, pixelViewport: CGRect? = nil, badgeOnly: Bool = false) -> Bool {
        guard clip.contains(point), session.tool == .stepNumber || count >= 2 else { return false }
        let hit = history.frontMark(at: point, in: image, clippedTo: clip, pixelViewport: pixelViewport)
        guard hit?.step != nil || (session.tool == .stepNumber && !badgeOnly) else { return false }
        finishText()
        if let hit {
            if hit.step != nil {
                session.tool = .stepNumber
                if count >= 2 {
                    beginText(hit, caretAt: nil)
                } else {
                    textEditing = .selected(hit.id)
                    stepGesture = .move(hit, from: point)
                }
            } else if hit.kind == .text {
                clickText(at: point, count: count, image: image, clip: clip, captureWidth: captureWidth, session: session)
            } else {
                deselect()
            }
        } else {
            deselect()
            stepGesture = .place(ImageFit.unitPoint(point, in: image), session.stepColor, captureWidth)
        }
        textChanged()
        return true
    }

    func dragStep(to point: CGPoint, image: CGRect, clip: CGRect) {
        stepPreview = stepGesture?.movedMark(to: point, image: image, clip: clip)
    }

    func endStep(at point: CGPoint, image: CGRect, clip: CGRect) {
        guard let gesture = stepGesture else { return }
        cancelStep()
        switch gesture {
        case .place(let start, let color, let width):
            beginText(history.placeStep(at: start, color: color, captureWidth: width), caretAt: nil)
        case .move:
            if let mark = gesture.movedMark(to: point, image: image, clip: clip) { history.commitMark(mark) }
        }
        textChanged()
    }

    func cancelStep() {
        stepGesture = nil
        stepPreview = nil
    }

    func updateViewport(image: CGRect, clip: CGRect) {
        input.setViewport(image: image, clip: clip)
        clearHiddenSelection()
    }

    func selectTool(_ tool: Annotation.Kind?, in session: ShotAnnotationState) {
        cancelStep()
        finishText()
        deselect()
        session.tool = tool
    }

    func stepHistory(redo: Bool) {
        guard redo ? canRedo : canUndo else { return }
        cancelStep()
        finishText()
        if redo { history.redo() } else { history.undo() }
        clearHiddenSelection()
        textChanged()
    }

    func deleteSelection(with event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection([.command, .shift, .option, .control])
        guard modifiers.isEmpty, [kVK_Delete, kVK_ForwardDelete].contains(Int(event.keyCode)),
              draft == nil else { return false }
        finishTextResize()
        guard let selectedMark else { return true }
        cancelStep()
        history.deleteMark(id: selectedMark)
        deselect()
        return true
    }

    private func clearHiddenSelection() {
        if let selectedMark, committedMark(selectedMark).map(input.isVisible) != true { textEditing = .none }
    }

    private func textChanged() {
        lastUndoAvailability = (canUndo, canRedo)
        onTextChange?()
    }
}
