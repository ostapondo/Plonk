import CoreGraphics
import Testing

@testable import plonk

struct AnnotationHistoryTests {
    private let start = CGPoint(x: 0.2, y: 0.25)
    private let end = CGPoint(x: 0.6, y: 0.75)

    @Test func oneGestureIsOneUndoableMark() {
        var interaction = AnnotationInteraction()
        interaction.begin(.pen, at: start, color: 0, width: 0.01)
        interaction.drag(to: CGPoint(x: 0.3, y: 0.5))
        interaction.end(at: end)
        #expect(interaction.annotations.count == 1)
        #expect(interaction.annotations.first?.points.count == 3)
        interaction.undo()
        #expect(interaction.annotations.isEmpty)
        #expect(interaction.canRedo)
        interaction.redo()
        #expect(interaction.annotations.first?.points.last == end)
    }

    @Test func shapeKeepsOnlyTheStartAndFinalPoint() {
        var interaction = AnnotationInteraction()
        interaction.begin(.rectangle, at: start, color: 0, width: 0.01)
        interaction.drag(to: CGPoint(x: 0.4, y: 0.5))
        interaction.end(at: end)
        #expect(interaction.annotations.first?.points == [start, end])
    }

    @Test(
        arguments: [Annotation.Kind.line, .arrow],
        [
            CGPoint(x: 0.75, y: 0.5), CGPoint(x: 0.5, y: 0.75),
            CGPoint(x: 0.75, y: 0.75), CGPoint(x: -0.25, y: 0.25),
        ])
    func lineBasedMarksReplaceThePreviewEndpointAndUseTheReleasePoint(_ kind: Annotation.Kind, end: CGPoint) {
        let start = CGPoint(x: 0.5, y: 0.5)
        let bend = CGPoint(x: 0.625, y: 0.25)
        var interaction = AnnotationInteraction()
        interaction.begin(kind, at: start, color: 0, width: 0.01)
        interaction.drag(to: bend)
        #expect(interaction.live?.points == [start, bend])
        interaction.drag(to: start)
        #expect(interaction.live?.points == [start])
        interaction.end(at: end)
        #expect(interaction.live == nil)
        #expect(interaction.annotations.map(\.points) == [[start, end]])
    }

    @Test func emptyLinesPreserveRedoAndAValidLineReplacesIt() {
        var interaction = AnnotationInteraction()
        interaction.begin(.line, at: start, color: 0, width: 0.01)
        interaction.end(at: end)
        interaction.begin(.arrow, at: start, color: 1, width: 0.02)
        interaction.end(at: end)
        interaction.undo()

        for returnsAfterDrag in [false, true] {
            interaction.begin(.line, at: start, color: 2, width: 0.03)
            if returnsAfterDrag { interaction.drag(to: end) }
            interaction.end(at: start)
            #expect(interaction.live == nil)
            #expect(interaction.canRedo)
            #expect(interaction.annotations.map(\.kind) == [.line])
        }

        interaction.redo()
        #expect(interaction.annotations.map(\.kind) == [.line, .arrow])
        interaction.undo()
        interaction.begin(.line, at: end, color: 2, width: 0.03)
        interaction.end(at: start)
        #expect(!interaction.canRedo)
        #expect(interaction.annotations.map(\.kind) == [.line, .line])
    }

    @Test func aNewMarkAfterUndoClearsRedo() {
        var interaction = AnnotationInteraction()
        interaction.begin(.rectangle, at: start, color: 0, width: 0.01)
        interaction.end(at: end)
        interaction.undo()
        interaction.begin(.ellipse, at: start, color: 0, width: 0.01)
        #expect(interaction.canRedo)
        interaction.end(at: end)
        #expect(!interaction.canRedo)
        #expect(interaction.annotations.map(\.kind) == [.ellipse])
    }

    @Test func zeroLengthGestureDoesNotClearRedo() {
        var interaction = AnnotationInteraction()
        interaction.begin(.pen, at: start, color: 0, width: 0.01)
        interaction.end(at: end)
        interaction.undo()
        interaction.begin(.ellipse, at: start, color: 0, width: 0.01)
        interaction.end(at: start)
        #expect(interaction.canRedo)
        #expect(interaction.annotations.isEmpty)
    }

    @Test func cropRebasesMarksWithoutClampingPointsOutsideTheCrop() throws {
        var interaction = AnnotationInteraction()
        interaction.begin(.arrow, at: start, color: 0, width: 0.01)
        interaction.end(at: end)
        let crop = CGRect(x: 0.3, y: 0.25, width: 0.5, height: 0.5)
        let mark = try #require(interaction.history.rebased(to: crop).annotations.first)
        let first = try #require(mark.points.first)
        #expect(abs(first.x + 0.2) < 0.00001)
        #expect(first.y == 0)
        #expect(mark.width == 0.02)
        #expect(mark.arrowHeadWidth == 0.024)
    }

    @Test func handoffKeepsBothUndoAndRedoInCropCoordinates() {
        var interaction = AnnotationInteraction()
        interaction.begin(.rectangle, at: start, color: 0, width: 0.01)
        interaction.end(at: end)
        interaction.begin(.pen, at: CGPoint(x: 0.5, y: 0.5), color: 0, width: 0.03)
        interaction.end(at: end)
        interaction.undo()

        var handoff = interaction.history.rebased(to: CGRect(x: 0.25, y: 0.25, width: 0.5, height: 0.5))
        handoff.undo()
        #expect(handoff.annotations.isEmpty)
        handoff.redo()
        handoff.redo()
        #expect(handoff.annotations.map(\.kind) == [.rectangle, .pen])
        #expect(handoff.annotations.last?.points.first == CGPoint(x: 0.5, y: 0.5))
        #expect(handoff.annotations.last?.width == 0.06)
    }
}
