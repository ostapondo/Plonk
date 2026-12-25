import CoreGraphics
import Testing
@testable import plonk

struct AnnotationConstraintTests {
    private let imageSize = CGSize(width: 800, height: 400)
    private let start = CGPoint(x: 0.5, y: 0.5)

    @Test(arguments: [Annotation.Kind.rectangle, .ellipse])
    func maximumImagePixelDeltaAppliesInAllDirections(kind: Annotation.Kind) {
        let endpoints: [(pointer: CGPoint, corner: CGPoint)] = [
            (.init(x: 0.75, y: 0.5), .init(x: 0.75, y: 1)),
            (.init(x: 0.25, y: 0.5), .init(x: 0.25, y: 1)),
            (.init(x: 0.5, y: 0.75), .init(x: 0.625, y: 0.75)),
            (.init(x: 0.5, y: 0.25), .init(x: 0.625, y: 0.25)),
            (.init(x: 0.625, y: 0.875), .init(x: 0.6875, y: 0.875)),
            (.init(x: 0.375, y: 0.875), .init(x: 0.3125, y: 0.875)),
            (.init(x: 0.625, y: 0.125), .init(x: 0.6875, y: 0.125)),
            (.init(x: 0.375, y: 0.125), .init(x: 0.3125, y: 0.125))
        ]
        for (pointer, corner) in endpoints {
            var interaction = AnnotationInteraction()
            interaction.begin(kind, at: start, color: 0, width: 0.01)
            interaction.drag(to: pointer, constrainedIn: imageSize)
            #expect(interaction.live?.points == [start, corner])
        }
    }

    @Test func togglingUsesTheLastRawPointerAndCommitsOneUndoableMark() throws {
        let pointer = CGPoint(x: 0.75, y: 0.625)
        var interaction = AnnotationInteraction()
        interaction.begin(.rectangle, at: start, color: 2, width: 0.01)
        interaction.drag(to: pointer)

        interaction.updateShiftConstraint(in: imageSize)
        #expect(interaction.live?.points == [start, CGPoint(x: 0.75, y: 1)])
        interaction.updateShiftConstraint(in: nil)
        #expect(interaction.live?.points == [start, pointer])
        interaction.updateShiftConstraint(in: imageSize)

        let preview = try #require(interaction.live)
        interaction.end(at: pointer, constrainedIn: imageSize)
        interaction.updateShiftConstraint(in: nil)
        #expect(interaction.annotations == [preview])
        interaction.undo()
        #expect(!interaction.canUndo)
        interaction.redo()
        #expect(interaction.annotations == [preview])
    }

    @Test func returningToTheAnchorLeavesTheRedoStackIntact() {
        var interaction = AnnotationInteraction()
        interaction.begin(.ellipse, at: start, color: 0, width: 0.01)
        interaction.end(at: CGPoint(x: 0.75, y: 0.75), constrainedIn: imageSize)
        interaction.undo()

        interaction.begin(.ellipse, at: start, color: 0, width: 0.01)
        interaction.drag(to: CGPoint(x: 0.75, y: 0.75), constrainedIn: imageSize)
        interaction.drag(to: start, constrainedIn: imageSize)
        interaction.updateShiftConstraint(in: nil)
        #expect(interaction.live?.points == [start])
        interaction.end(at: start, constrainedIn: imageSize)
        #expect(interaction.live == nil)
        #expect(interaction.annotations.isEmpty)
        #expect(interaction.canRedo)
    }

    @Test(arguments: [Annotation.Kind.pen, .highlight])
    func otherToolsKeepTheirOriginalPoints(kind: Annotation.Kind) {
        let middle = CGPoint(x: 0.75, y: 0.75)
        let end = CGPoint(x: 0.625, y: 0.75)
        var interaction = AnnotationInteraction()
        interaction.begin(kind, at: start, color: 0, width: 0.01)
        interaction.drag(to: middle, constrainedIn: imageSize)
        interaction.updateShiftConstraint(in: nil)
        #expect(interaction.live?.points == [start, middle])
        interaction.end(at: end, constrainedIn: imageSize)
        #expect(interaction.annotations.first?.points == [start, middle, end])
    }

    @Test func rebasingKeepsTheSquareAndItsStyleBeyondTheCropBoundary() throws {
        let start = CGPoint(x: 0.625, y: 0.5)
        var interaction = AnnotationInteraction()
        interaction.begin(.rectangle, at: start, color: 2, width: 0.01)
        interaction.end(at: CGPoint(x: 0.6875, y: 0.875), constrainedIn: imageSize)

        let crop = CGRect(x: 0.25, y: 0.25, width: 0.5, height: 0.5)
        let mark = try #require(interaction.history.rebased(to: crop).annotations.first)
        #expect(mark.boundingRect(in: CGSize(width: 400, height: 200)) ==
                CGRect(x: 300, y: 100, width: 150, height: 150))
        #expect(mark.boundingRect(in: CGSize(width: 200, height: 100)) ==
                CGRect(x: 150, y: 50, width: 75, height: 75))
        #expect(mark.colorIndex == 2)
        #expect(mark.width == 0.02)
    }
}
