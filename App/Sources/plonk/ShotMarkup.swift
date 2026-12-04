import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Per-canvas marks and selection. Tool defaults and temporary styles belong to the capture session.
@MainActor
final class ShotMarkup: ObservableObject {
    @Published var history: AnnotationHistory
    @Published private(set) var selectedText: UUID?
    @Published private(set) var draft: Annotation?
    var onTextChange: (() -> Void)?

    private(set) lazy var input: ShotTextInput = {
        let input = ShotTextInput()
        input.onFinish = { [weak self] in self?.finishText() }
        input.onChange = { [weak self] in self?.textChanged() }
        return input
    }()

    init(history: AnnotationHistory = .init()) {
        self.history = history
    }

    var visibleMarks: [Annotation] {
        guard let draft else { return history.annotations }
        return history.annotations.filter { $0.id != draft.id }
    }

    var canUndo: Bool { draft != nil ? input.canUndo : history.canUndo }
    var canRedo: Bool { draft != nil ? input.canRedo : history.canRedo }

    private var selectedMark: Annotation? { history.annotations.first { $0.id == selectedText } }

    func textStyle(_ session: ShotAnnotationState) -> Binding<AnnotationStyle> {
        Binding(
            get: { self.draft?.textStyle ?? self.selectedMark?.textStyle ?? session.styles.text },
            set: { style in
                if self.draft != nil {
                    self.updateDraftStyle(style)
                } else if var mark = self.selectedMark {
                    mark.textStyle = style
                    self.history.commitText(mark)
                    self.textChanged()
                } else {
                    session.styles.text = style
                }
            }
        )
    }

    private func updateDraftStyle(_ style: AnnotationStyle) {
        guard var mark = draft, let previous = mark.textStyle, previous != style else { return }
        mark.textStyle = style
        draft = mark
        input.updateStyle(mark) { [weak self] in self?.updateDraftStyle(previous) }
        textChanged()
    }

    @discardableResult
    func clickText(at point: CGPoint, count: Int, image: CGRect, clip: CGRect,
                   captureWidth: CGFloat, session: ShotAnnotationState) -> Bool {
        guard session.tool == .text || count >= 2 else { return false }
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
        guard var mark = draft, let content = input.finish() else { return }
        mark.text?.content = content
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
        if draft != nil {
            input.stepHistory(redo: redo)
        } else {
            if redo { history.redo() } else { history.undo() }
            if selectedMark == nil { selectedText = nil }
        }
        textChanged()
    }

    func deleteSelection(with event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection([.command, .shift, .option, .control])
        guard modifiers.isEmpty, [kVK_Delete, kVK_ForwardDelete].contains(Int(event.keyCode)),
              draft == nil else { return false }
        if let selectedText {
            history.deleteText(id: selectedText)
            deselectText()
        }
        return true
    }

    private func textChanged() {
        objectWillChange.send()
        onTextChange?()
    }
}
