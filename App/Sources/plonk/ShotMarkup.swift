import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Per-canvas marks and selection. Tool defaults and temporary styles belong to the capture session.
@MainActor
final class ShotMarkup: ObservableObject {
    @Published var interaction: AnnotationInteraction
    @Published private(set) var draft: Annotation?
    @Published private var stepPreview: Annotation?
    private var stepGesture: ShotStepGesture?
    var isTrackingStep: Bool { stepGesture != nil }
    var history: AnnotationHistory { interaction.history }
    var selectedMark: UUID? { interaction.selectedID }
    var activeStep: Annotation? {
        if let draft, draft.step != nil { return draft }
        guard let mark = interaction.selectedMark, mark.step != nil else { return nil }
        return mark
    }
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
        interaction = AnnotationInteraction(history: history)
        self.mosaicSource = mosaicSource
        if let textDraft {
            draft = textDraft.mark
            input.begin(textDraft.mark, caretAt: nil, selection: textDraft.selection)
        }
    }

    var selectedText: UUID? {
        guard let mark = interaction.selectedMark, mark.kind == .text else { return nil }
        return mark.id
    }

    var visibleMarks: [Annotation] {
        if let draft, draft.kind == .text { return history.annotations.filter { $0.id != draft.id } }
        if let preview = draft ?? stepPreview ?? interaction.sizeTransaction?.preview {
            return history.annotations.map { $0.id == preview.id ? preview : $0 }
        }
        return history.annotations
    }

    var canUndo: Bool { !input.hasMarkedText && (history.canUndo || hasPendingTextChange) }
    var canRedo: Bool { !input.hasMarkedText && interaction.canRedo && !hasPendingTextChange }

    var textDraft: ShotTextDraft? {
        guard let mark = pendingText, let selection = input.committedSelection else { return nil }
        return ShotTextDraft(mark: mark, selection: selection)
    }

    private var activeTextStyle: AnnotationStyle? {
        if let draft { return draft.textStyle }
        guard let mark = interaction.selectedMark, mark.kind == .text else { return nil }
        return mark.textStyle
    }

    private var pendingText: Annotation? {
        guard var mark = draft, let content = input.committedContent else { return nil }
        mark.draftContent = content
        return mark
    }

    private var hasPendingTextChange: Bool {
        guard let mark = pendingText else { return false }
        return mark.committedDraft != history.annotation(id: mark.id)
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
        session.styles.text = session.styles.text.applyingChanges(from: previous, to: style)
        if var mark = draft {
            mark.textStyle = style
            draft = mark
            input.updateStyle(mark)
        } else if var mark = interaction.selectedMark, mark.kind == .text {
            mark.textStyle = style
            interaction.updateSelected(mark)
        }
        markupChanged()
    }

    @discardableResult
    func clickText(at point: CGPoint, count: Int, image: CGRect, clip: CGRect,
                   captureWidth: CGFloat, session: ShotAnnotationState) -> Bool {
        guard clip.contains(point) else { return false }
        finishText()
        let hit = interaction.hitTest.text(at: point, in: image, clippedTo: clip)
        guard session.tool == .text || hit != nil else { return false }
        if session.tool != .text { session.tool = .text }
        if let hit {
            if count >= 2 { beginText(hit, caretAt: point) }
            else { interaction.select(hit.id) }
        } else {
            let mark = Annotation.text(at: ImageFit.unitPoint(point, in: image), style: session.styles.text,
                                       captureWidth: captureWidth)
            beginText(mark, caretAt: nil)
        }
        markupChanged()
        return true
    }

    private func beginText(_ mark: Annotation, caretAt point: CGPoint?) {
        interaction.select(nil)
        draft = mark
        input.begin(mark, caretAt: point)
    }

    func finishText() {
        interaction.finishSizeEditing()
        guard let mark = pendingText else { return }
        input.finish()
        draft = nil
        let id = interaction.commitText(mark)
        interaction.select(id)
        markupChanged()
    }

    func deselectText() {
        guard selectedText != nil || activeStep != nil else { return }
        deselect()
    }

    func deselect() {
        guard selectedMark != nil else { return }
        interaction.select(nil)
        markupChanged()
    }

    func beginStep(at point: CGPoint, count: Int, image: CGRect, captureWidth: CGFloat,
                   session: ShotAnnotationState, existing mark: Annotation? = nil) {
        if let mark {
            if session.tool != .stepNumber { session.tool = .stepNumber }
            if count >= 2 {
                beginText(mark, caretAt: nil)
            } else {
                interaction.select(mark.id)
                stepGesture = .move(mark, from: point)
            }
        } else {
            interaction.select(nil)
            stepGesture = .place(ImageFit.unitPoint(point, in: image), color: session.stepColor,
                                 diameter: session.stepDiameter, captureWidth: captureWidth)
        }
        markupChanged()
    }

    func dragStep(to point: CGPoint, image: CGRect, clip: CGRect) {
        stepPreview = stepGesture?.movedMark(to: point, image: image, clip: clip)
    }

    func endStep(at point: CGPoint, image: CGRect, clip: CGRect) {
        guard let gesture = stepGesture else { return }
        cancelStep()
        switch gesture {
        case .place(let start, let color, let diameter, let width):
            beginText(interaction.placeStep(at: start, color: color, captureWidth: width, diameter: diameter), caretAt: nil)
        case .move:
            if let mark = gesture.movedMark(to: point, image: image, clip: clip) { interaction.updateSelected(mark) }
        }
        markupChanged()
    }

    func cancelStep() {
        stepGesture = nil
        stepPreview = nil
    }

    func updateViewport(image: CGRect, clip: CGRect) {
        input.setViewport(image: image, clip: clip)
        if let mark = interaction.selectedMark, mark.step != nil, !input.isVisible(mark) {
            interaction.select(nil)
        }
    }

    func selectTool(_ tool: Annotation.Kind?, in session: ShotAnnotationState) {
        cancelStep()
        finishText()
        interaction.select(nil)
        interaction.finishHighlightStyleEditing()
        session.tool = tool
    }

    func stepHistory(redo: Bool) {
        guard redo ? canRedo : canUndo else { return }
        cancelStep()
        finishText()
        if redo { interaction.redo() } else { interaction.undo() }
        markupChanged()
    }

    func deleteSelection(with event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection([.command, .shift, .option, .control])
        guard modifiers.isEmpty, [kVK_Delete, kVK_ForwardDelete].contains(Int(event.keyCode)),
              draft == nil, let selectedMark else { return false }
        interaction.finishSizeEditing()
        cancelStep()
        interaction.remove(id: selectedMark)
        markupChanged()
        return true
    }

    func updateStepStyle(_ change: (inout Annotation) -> Void) {
        guard var mark = activeStep else { return }
        change(&mark)
        if draft?.id == mark.id {
            draft = mark
            input.updateStyle(mark)
        } else {
            interaction.updateSelected(mark)
        }
        markupChanged()
    }

    func markupChanged() {
        lastUndoAvailability = (canUndo, canRedo)
        onChange?()
    }
}
