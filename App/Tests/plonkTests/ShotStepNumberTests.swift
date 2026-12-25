import AppKit
import SwiftUI
import Testing
@testable import plonk

@MainActor
struct ShotStepNumberTests {
    private let image = CGRect(x: 10, y: 20, width: 200, height: 100)

    @Test func newBadgeUsesTheSavedColorAndClampedSize() throws {
        let directory = TempDir()
        let store = ConfigStore(directory: directory.url)
        store.update { $0.shotAnnotationStyles.stepNumber = AnnotationStyle(width: 145, color: .blue) }
        let restored = ConfigStore(directory: directory.url)
        restored.load()
        let defaults = restored.config.shotAnnotationStyles
        #expect(defaults.stepNumber == AnnotationStyle(width: 144, color: .blue))

        let state = ShotAnnotationState(defaults: defaults)
        state.tool = .stepNumber
        let marks = ShotMarkup()
        let center = CGPoint(x: image.midX, y: image.midY)
        #expect(pressStep(in: marks, at: center, count: 1, session: state))
        marks.endGesture(at: center, shift: false, clicks: 1)
        let badge = try #require(marks.history.annotations.first?.stepBadge(in: image))
        #expect(badge.color == .blue)
        #expect(badge.bounds.height == 144)
    }

    @Test func aStepLandsOnTopOfAnotherMark() throws {
        let state = ShotAnnotationState(defaults: .init())
        state.tool = .stepNumber
        let marks = ShotMarkup()
        marks.interaction.begin(.highlight, at: CGPoint(x: 0, y: 0.5), color: 0, width: 0.1)
        marks.interaction.end(at: CGPoint(x: 1, y: 0.5))
        let center = CGPoint(x: image.midX, y: image.midY)
        let viewport = AnnotationViewport(image: image, pixels: CGRect(origin: .zero, size: image.size))
        try #require(marks.beginGesture(at: center, clicks: 1, in: viewport, session: state, captureWidth: image.width))
        marks.endGesture(at: center, shift: false, clicks: 1)
        #expect(marks.history.annotations.map(\.kind) == [.highlight, .stepNumber])
    }

    @Test func numberingUsesTheMaximumAcrossTheWholeHistoryState() throws {
        var history = AnnotationHistory()
        #expect(history.nextStepNumber == 1)
        for x in [0.1, 0.2, 0.9] {
            history.placeStep(at: CGPoint(x: x, y: 0.5), color: .red, captureWidth: 200)
        }
        let second = history.annotations[1]
        let third = history.annotations[2]
        history.remove(id: second.id)
        #expect(history.annotations.compactMap { $0.step?.number } == [1, 3])
        #expect(history.nextStepNumber == 4)
        var cropped = history.rebased(to: CGRect(x: 0, y: 0, width: 0.5, height: 1))
        #expect(cropped.annotations.last?.points.first?.x == 1.8)
        #expect(cropped.nextStepNumber == 4)
        cropped.remove(id: third.id)
        #expect(cropped.nextStepNumber == 2)
        cropped.undo()
        #expect(cropped.nextStepNumber == 4)
        cropped.redo()
        #expect(cropped.nextStepNumber == 2)
    }

    @Test func notesPreserveWhitespaceAroundContentAndClearWithoutDeletingTheBadge() throws {
        var history = AnnotationHistory()
        history.placeStep(at: .zero, color: .white, captureWidth: 200)
        var mark = try #require(history.annotations.first)
        mark.step?.note = "  One\nTwo  "
        history.commitText(mark)
        #expect(history.annotations.first?.step?.note == "  One\nTwo  ")
        mark.step?.note = " \n\t "
        history.commitText(mark)
        #expect(history.annotations.first?.id == mark.id)
        #expect(history.annotations.first?.step?.note == "")
        history.undo()
        #expect(history.annotations.first?.step?.note == "  One\nTwo  ")
        history.undo()
        #expect(history.annotations.first?.step?.note == "")
        history.commitText(mark)
        #expect(history.canRedo)
    }

    @Test func croppedHistoryReplaysTheSameBadgePositionsAndMixedOperations() throws {
        let state = ShotAnnotationState(defaults: .init())
        state.tool = .stepNumber
        let marks = ShotMarkup()
        let center = CGPoint(x: 110, y: 70)
        let moved = CGPoint(x: 130, y: 80)
        let crop = CGRect(x: 0.25, y: 0.2, width: 0.5, height: 0.6)
        let croppedImage = CGRect(x: 60, y: 40, width: 100, height: 60)
        marks.interaction.placeStep(at: CGPoint(x: 0.5, y: 0.5), color: .red, captureWidth: image.width)
        #expect(pressStep(in: marks, at: center, count: 1, session: state))
        marks.endGesture(at: moved, shift: false, clicks: 1)
        marks.stepColor(state).wrappedValue = .blue
        marks.interaction.begin(.rectangle, at: .zero, color: 0, width: 0.01)
        marks.interaction.end(at: CGPoint(x: 0.15, y: 0.3))
        marks.stepHistory(redo: false)
        let rebased = ShotMarkup(history: marks.history.rebased(to: crop))

        func expectBadge(at point: CGPoint, color: AnnotationColor) throws {
            let badge = try #require(rebased.history.annotations.first?.stepBadge(in: croppedImage))
            #expect(abs(badge.center.x - point.x) < 0.01)
            #expect(abs(badge.center.y - point.y) < 0.01)
            #expect(abs(badge.bounds.height - 23) < 0.01)
            #expect(badge.color == color)
        }

        rebased.stepHistory(redo: true)
        #expect(rebased.history.annotations.map(\.kind) == [.stepNumber, .rectangle])
        rebased.stepHistory(redo: false)
        try expectBadge(at: moved, color: .blue)
        rebased.stepHistory(redo: false)
        try expectBadge(at: moved, color: .red)
        rebased.stepHistory(redo: false)
        try expectBadge(at: center, color: .red)
    }

    @Test func hitTestingUsesTheClippedBadgeShapeAndDrawingOrder() throws {
        var history = AnnotationHistory()
        history.placeStep(at: CGPoint(x: 0.5, y: 0.5), color: .red, captureWidth: 200)
        let first = try #require(history.annotations.first)
        history.placeStep(at: CGPoint(x: 0.5, y: 0.5), color: .blue, captureWidth: 200)
        let front = try #require(history.annotations.last)
        let center = CGPoint(x: 110, y: 70)
        let partial = CGRect(x: 111, y: 66, width: 40, height: 10)
        let pixels = CGRect(origin: .zero, size: image.size)
        func frontMark(at point: CGPoint, clippedTo clip: CGRect) -> Annotation? {
            let viewport = AnnotationViewport(image: image, clip: clip, pixels: pixels)
            guard let local = viewport.localPoint(point) else { return nil }
            return AnnotationHitTest(annotations: history.annotations, selected: nil)
                .frontMark(at: local, size: image.size, viewport: pixels)
        }
        #expect(frontMark(at: center, clippedTo: partial) == nil)
        #expect(frontMark(at: CGPoint(x: 112, y: 70), clippedTo: partial)?.id == front.id)
        #expect(frontMark(at: CGPoint(x: 100, y: 60), clippedTo: image) == nil)
        history.append(Annotation(kind: .line, points: [CGPoint(x: 0.25, y: 0.5), CGPoint(x: 0.75, y: 0.5)],
                                  colorIndex: 0, width: 0.02))
        #expect(frontMark(at: center, clippedTo: image)?.kind == .line)
        history.undo()
        history.remove(id: front.id)
        #expect(frontMark(at: center, clippedTo: image)?.id == first.id)
    }

    @Test func gestureUsesTheDownPointAndMovesWithoutJumping() throws {
        let state = ShotAnnotationState(defaults: .init())
        state.tool = .stepNumber
        let marks = ShotMarkup()
        let down = CGPoint(x: 110, y: 70)
        let edge = CGPoint(x: 116, y: 70)
        let clip = CGRect(x: 50, y: 40, width: 120, height: 60)
        #expect(pressStep(in: marks, at: down, count: 1, clip: clip, session: state))
        marks.endGesture(at: CGPoint(x: 160, y: 90), shift: false, clicks: 1)
        let first = try #require(marks.history.annotations.first)
        #expect(first.points == [CGPoint(x: 0.5, y: 0.5)])
        #expect(marks.draft?.id == first.id)
        #expect(pressStep(in: marks, at: edge, count: 1, clip: clip, session: state))
        marks.dragGesture(to: CGPoint(x: 126, y: 70), shift: false)
        let preview = try #require(marks.preview.resolved().first?.points.first)
        #expect(abs(preview.x - 0.55) <= CGFloat.ulpOfOne)
        marks.endGesture(at: CGPoint(x: 240, y: 70), shift: false, clicks: 1)
        #expect(marks.history.annotations.first?.points.first?.x == 0.8)
        #expect(marks.history.annotations.first?.id == first.id)
        marks.stepHistory(redo: false)
        #expect(marks.history.annotations.first == first)
        #expect(pressStep(in: marks, at: edge, count: 1, clip: clip, session: state))
        marks.endGesture(at: CGPoint(x: edge.x + 0.4, y: edge.y), shift: false, clicks: 1)
        #expect(marks.canRedo)
    }

    @Test func colorChangesRespectSelectionAndRemainLocalToThisScreenshot() throws {
        let state = ShotAnnotationState(defaults: .init(text: .init(width: 24, color: .purple)))
        state.tool = .stepNumber
        let marks = ShotMarkup()
        #expect(marks.stepColor(state).wrappedValue == .red)
        let left = CGPoint(x: 60, y: 70)
        let right = CGPoint(x: 160, y: 70)
        for point in [left, right] {
            #expect(pressStep(in: marks, at: point, count: 1, session: state))
            marks.endGesture(at: point, shift: false, clicks: 1)
        }
        marks.selectTool(.rectangle, in: state)
        marks.selectTool(.stepNumber, in: state)
        marks.stepColor(state).wrappedValue = .blue
        #expect(marks.history.annotations.map(\.colorIndex) == [0, 0])
        #expect(pressStep(in: marks, at: left, count: 1, session: state))
        marks.endGesture(at: left, shift: false, clicks: 1)
        #expect(marks.stepColor(state).wrappedValue == .red)
        marks.stepColor(state).wrappedValue = .white
        #expect(marks.history.annotations.map(\.colorIndex) == [AnnotationColor.white.index, 0])
        marks.stepHistory(redo: false)
        #expect(marks.stepColor(state).wrappedValue == .red)
        marks.stepHistory(redo: true)
        marks.updateViewport(image: image, clip: CGRect(x: 68, y: 20, width: 142, height: 100))
        #expect(marks.selectedMark == marks.history.annotations.first?.id)
        marks.updateViewport(image: image, clip: CGRect(x: 72, y: 20, width: 138, height: 100))
        #expect(marks.selectedMark == nil)
        #expect(marks.history.nextStepNumber == 3)
        #expect(marks.stepColor(state).wrappedValue == .white)
        #expect(ShotAnnotationState(defaults: .init()).stepColor == .red)
    }

    @Test func quickActionsSizeDialPreviewsTheSelectedBadgeAndCommitsOneChange() throws {
        let state = ShotAnnotationState(defaults: .init())
        state.tool = .stepNumber
        let marks = ShotMarkup()
        let center = CGPoint(x: 110, y: 70)
        let original = marks.interaction.placeStep(at: CGPoint(x: 0.5, y: 0.5), color: .red, captureWidth: image.width)
        #expect(pressStep(in: marks, at: center, count: 1, session: state))
        marks.endGesture(at: center, shift: false, clicks: 1)
        let dial = QuickShotStyleControls(kind: .stepNumber, annotation: state, marks: marks,
                                         viewWidth: image.width, sizeHovered: .constant(false)).sizeDial
        #expect(dial.value == 23)

        dial.onEditingChanged(true)
        dial.value = 31
        #expect(marks.preview.resolved().first?.step?.diameter == 31)
        #expect(marks.history.annotations == [original])
        dial.value = 42
        dial.onEditingChanged(false)
        let badge = try #require(marks.history.annotations.first?.stepBadge(in: image))
        #expect(badge.bounds.height == 42)
        #expect(badge.center == center)

        marks.stepHistory(redo: false)
        #expect(marks.history.annotations == [original])
        marks.stepHistory(redo: true)
        #expect(marks.history.annotations.first?.step?.diameter == 42)

        marks.deselect()
        let next = CGPoint(x: 170, y: 70)
        #expect(pressStep(in: marks, at: next, count: 1, session: state))
        marks.endGesture(at: next, shift: false, clicks: 1)
        #expect(marks.draft?.step?.diameter == 42)
        #expect(ShotAnnotationState(defaults: .init()).stepDiameter == 23)
    }

    @Test(arguments: [false, true])
    func noteAndSelectionSurviveHandoffAsOneEdit(isComposing: Bool) throws {
        let state = ShotAnnotationState(defaults: .init())
        state.tool = .stepNumber
        let marks = ShotMarkup()
        let center = CGPoint(x: 110, y: 70)
        marks.interaction.placeStep(at: CGPoint(x: 0.5, y: 0.5), color: .red, captureWidth: 200)
        #expect(pressStep(in: marks, at: center, count: 2, session: state))
        let editor = try #require((marks.input.subviews.first as? ShotStepNoteBubble)?.scroll.documentView as? NSTextView)
        editor.string = "Draft"
        let selection = NSRange(location: 1, length: 3)
        editor.setSelectedRange(selection)
        if isComposing {
            editor.setMarkedText("ni", selectedRange: NSRange(location: 2, length: 0), replacementRange: selection)
            #expect(marks.input.hasMarkedText)
        }
        #expect(marks.preview.resolved().count == 1)
        let draft = try #require(marks.textDraft)
        let handoff = ShotMarkup(history: marks.history, textDraft: draft)
        #expect(handoff.input.committedContent == "Draft")
        #expect(handoff.input.committedSelection == selection)
        #expect(!handoff.input.hasMarkedText)
        #expect(handoff.history.annotations.first?.step?.note == "")
        handoff.finishText()
        #expect(handoff.history.annotations.first?.step?.note == "Draft")
        handoff.stepHistory(redo: false)
        #expect(handoff.history.annotations.first?.step?.note == "")
        #expect(handoff.history.annotations.count == 1)
    }

    private func pressStep(in marks: ShotMarkup, at point: CGPoint, count: Int, clip: CGRect? = nil,
                           session: ShotAnnotationState) -> Bool {
        marks.finishText()
        let viewport = AnnotationViewport(image: image, clip: clip, pixels: CGRect(origin: .zero, size: image.size))
        let handled = marks.beginGesture(at: point, clicks: count, in: viewport, session: session,
                                         captureWidth: image.width)
        return handled && (marks.isTrackingGesture || marks.draft?.step != nil)
    }

    @Test func bubblePrefersTheRightFlipsAtTheEdgeAndStaysInsideTheCanvas() {
        let clip = CGRect(x: 10, y: 20, width: 500, height: 100)
        let left = CGRect(x: 35, y: 40, width: 23, height: 23)
        let right = CGRect(x: 475, y: 80, width: 23, height: 23)
        let onRight = ShotStepNoteBubble.placement(badge: left, clip: clip, height: 0)
        let onLeft = ShotStepNoteBubble.placement(badge: right, clip: clip, height: 0)
        #expect(onRight.pointerOnLeft)
        #expect(onRight.frame.width == 216)
        #expect(onRight.textWidth == 168)
        #expect(onRight.frame.minX == left.maxX + 9)
        #expect(onRight.frame.height == 28)
        #expect(onRight.body.minX > left.maxX)
        #expect(!onLeft.pointerOnLeft)
        #expect(onLeft.frame.width == 216)
        #expect(onLeft.frame.maxX == right.minX - 9)
        let narrow = CGRect(x: 10, y: 20, width: 135, height: 70)
        let wrapped = ShotStepNoteBubble.placement(badge: left, clip: narrow, height: 200)
        #expect(wrapped.frame.width < 216)
        #expect(wrapped.textWidth < 168)
        #expect(wrapped.body.maxY == narrow.maxY)
        #expect(wrapped.body.minY == left.midY - 14)
        #expect(narrow.contains(wrapped.frame))
    }
}
