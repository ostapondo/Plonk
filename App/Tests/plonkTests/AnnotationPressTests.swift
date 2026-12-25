import AppKit
import Testing
@testable import plonk

@MainActor
struct AnnotationPressTests {
    let frame = CGRect(x: 0, y: 0, width: 400, height: 200)

    @Test func stepPlacementIsDeferredOnlyOnTheBody() {
        let mark = Annotation(kind: .rectangle, points: [.zero, CGPoint(x: 1, y: 1)], colorIndex: 0, width: 0.01)
        func press(_ hit: AnnotationHitTest.Hit?, drawing: Bool = true) -> AnnotationPress {
            AnnotationPress(hit: hit, tool: .stepNumber, clicks: 1, allowsDrawing: drawing)
        }
        guard case .edit(_, true) = press(.body(mark)),
              case .edit(_, false) = press(.handle(mark, .resize(.zero))),
              case .edit(_, false) = press(.outline(mark)),
              case .edit(_, false) = press(.body(mark), drawing: false),
              case .placeStep = press(nil),
              case .unhandled = press(nil, drawing: false) else {
            Issue.record("Unexpected step placement target")
            return
        }
    }

    @Test func secondPressCannotRetargetADragOrChangeTheLayerOrder() {
        let marks = ShotMarkup()
        let state = ShotAnnotationState(defaults: .init())
        state.tool = .stepNumber
        let viewport = AnnotationViewport(image: frame, pixels: frame)
        for y in [0.25, 0.75] {
            marks.interaction.begin(.line, at: CGPoint(x: 0.25, y: y), color: 0, width: 0.01)
            marks.interaction.end(at: CGPoint(x: 0.75, y: y))
        }
        let original = marks.history.annotations
        func press(_ y: CGFloat) {
            marks.beginGesture(at: CGPoint(x: 200, y: y), clicks: 1, in: viewport, session: state, captureWidth: 400)
        }
        press(50)
        press(150)
        let end = CGPoint(x: 200, y: 100)
        marks.dragGesture(to: end, shift: false)
        let preview = marks.preview.resolved()
        #expect(preview.map(\.id) == original.map(\.id))
        #expect(preview.first?.points.first?.y == 0.5)
        #expect(preview.last == original.last)
        #expect(marks.history.annotations == original)
        marks.endGesture(at: end, shift: false, clicks: 1)
        #expect(marks.history.annotations == preview)
        #expect(marks.history.nextStepNumber == 1)
        marks.stepHistory(redo: false)
        #expect(marks.history.annotations == original)
    }

    @Test func movingAStepUsesTheSameCancelableEditAsOtherMarks() {
        let marks = ShotMarkup()
        let state = ShotAnnotationState(defaults: .init())
        state.tool = .arrow
        let viewport = AnnotationViewport(image: frame, clip: frame.insetBy(dx: 40, dy: 20), pixels: frame)
        let original = marks.interaction.placeStep(at: CGPoint(x: 0.5, y: 0.5), color: .red, captureWidth: 400)
        let start = CGPoint(x: 200, y: 100)
        marks.beginGesture(at: start, clicks: 1, in: viewport, session: state, captureWidth: 400)
        marks.dragGesture(to: CGPoint(x: 480, y: -20), shift: true)
        #expect(marks.interaction.live?.id == original.id)
        #expect(marks.interaction.live?.points == [CGPoint(x: 0.9, y: 0.1)])
        #expect(marks.history.annotations == [original])
        #expect(marks.cancelGesture() == true)
        marks.endGesture(at: .zero, shift: false, clicks: 1)
        #expect(marks.preview.resolved() == [original])
        #expect(marks.selectedMark == original.id)
        marks.stepHistory(redo: false)
        #expect(marks.history.annotations.isEmpty)
    }

    @Test(arguments: [Annotation.Kind.arrow, .stepNumber])
    func toolChangeDiscardsTheGestureAndIgnoresLateRelease(_ tool: Annotation.Kind) {
        let marks = ShotMarkup()
        let state = ShotAnnotationState(defaults: .init())
        state.tool = tool
        let viewport = AnnotationViewport(image: frame, pixels: frame)
        marks.beginGesture(at: .zero, clicks: 1, in: viewport, session: state, captureWidth: 400)
        let end = CGPoint(x: 100, y: 100)
        marks.dragGesture(to: end, shift: false)
        marks.selectTool(.rectangle, in: state)
        marks.endGesture(at: end, shift: false, clicks: 1)
        #expect(!marks.isTrackingGesture)
        #expect(marks.preview.resolved().isEmpty)
        #expect(!marks.canUndo)
    }
}
