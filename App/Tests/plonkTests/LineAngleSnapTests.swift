import CoreGraphics
import Testing
@testable import plonk

struct LineAngleSnapTests {
    private let imageSize = CGSize(width: 800, height: 400)
    private let start = CGPoint(x: 0.5, y: 0.5)

    @Test(arguments: [0, 90, 180, 270], [-23, -22, -9, -6, 6, 9, 22, 23])
    func snapsToTheNearestDirectionAndPreservesLength(axis: Int, offset: Int) throws {
        let snappedOffsets = [-23: -30, -22: -15, -9: -15, -6: 0, 6: 0, 9: 15, 22: 15, 23: 30]
        var interaction = beginLine()
        interaction.drag(to: point(at: CGFloat(axis + offset)), constrainedIn: imageSize)
        let preview = try #require(interaction.live)
        let end = try #require(preview.points.last)
        let expected = point(at: CGFloat(axis + (try #require(snappedOffsets[offset]))))
        #expect(preview.points.first == start)
        #expect(abs(end.x - expected.x) < 1e-10)
        #expect(abs(end.y - expected.y) < 1e-10)
    }

    @Test(arguments: Array(0..<12), [-1.0, 1.0])
    func tiesRoundAwayFromZeroWithoutMovingNearbyAngles(step: Int, sign: CGFloat) throws {
        let boundary = CGFloat(step) * 15 + 7.5
        let lower = CGFloat(step) * 15
        for (angle, expectedAngle) in [(boundary - 1e-8, lower), (boundary, lower + 15),
                                       (boundary + 1e-8, lower + 15)] {
            var interaction = beginLine()
            interaction.end(at: point(at: sign * angle), constrainedIn: imageSize)
            let end = try #require(interaction.annotations.first?.points.last)
            let expected = point(at: sign * expectedAngle)
            #expect(abs(end.x - expected.x) < 1e-10)
            #expect(abs(end.y - expected.y) < 1e-10)
        }
    }

    @Test(arguments: [false, true])
    func shiftSwitchesTheLiveEndpointAndReleaseUsesItsOwnPointAndFlags(shiftAtRelease: Bool) throws {
        let pointer = point(at: 23)
        let release = point(at: 43)
        var interaction = beginLine()
        interaction.drag(to: pointer)
        #expect(interaction.live?.points == [start, pointer])
        interaction.updateShiftConstraint(in: imageSize)
        #expect(interaction.live?.points.last != pointer)
        interaction.updateShiftConstraint(in: nil)
        #expect(interaction.live?.points == [start, pointer])
        interaction.updateShiftConstraint(in: imageSize)
        let preview = try #require(interaction.live)

        interaction.end(at: release, constrainedIn: shiftAtRelease ? imageSize : nil)
        interaction.updateShiftConstraint(in: nil)
        #expect(interaction.live == nil)
        #expect(interaction.annotations.count == 1)
        let mark = try #require(interaction.annotations.first)
        #expect(mark != preview)
        let end = try #require(mark.points.last)
        if shiftAtRelease {
            let expected = point(at: 45)
            #expect(abs(end.x - expected.x) < 1e-10)
            #expect(abs(end.y - expected.y) < 1e-10)
        } else {
            #expect(end == release)
        }
        interaction.undo()
        #expect(interaction.annotations.isEmpty)
        interaction.redo()
        #expect(interaction.annotations == [mark])
        interaction.begin(.line, at: start, color: 0, width: 0.01)
        interaction.end(at: pointer)
        #expect(interaction.annotations.last?.points == [start, pointer])
    }

    @Test func arrowsSnapLikeLines() throws {
        var interaction = AnnotationInteraction()
        interaction.begin(.arrow, at: start, color: 0, width: 0.01)
        interaction.end(at: point(at: 40), constrainedIn: imageSize)
        let end = try #require(interaction.annotations.first?.points.last)
        let expected = point(at: 45)
        #expect(abs(end.x - expected.x) < 1e-10)
        #expect(abs(end.y - expected.y) < 1e-10)
    }

    @Test func clickAndReturnToStartPreserveRedo() {
        var interaction = beginLine()
        interaction.end(at: point(at: 43), constrainedIn: imageSize)
        let original = interaction.annotations
        interaction.undo()

        interaction.begin(.line, at: start, color: 0, width: 0.01)
        interaction.end(at: start, constrainedIn: imageSize)
        interaction.begin(.line, at: start, color: 0, width: 0.01)
        interaction.drag(to: point(at: 23), constrainedIn: imageSize)
        interaction.drag(to: start, constrainedIn: imageSize)
        #expect(interaction.live?.points == [start])
        interaction.end(at: start, constrainedIn: imageSize)

        #expect(interaction.live == nil)
        #expect(interaction.annotations.isEmpty)
        interaction.redo()
        #expect(interaction.annotations == original)
    }

    private func beginLine() -> AnnotationInteraction {
        var interaction = AnnotationInteraction()
        interaction.begin(.line, at: start, color: 0, width: 0.01)
        return interaction
    }

    private func point(at degrees: CGFloat) -> CGPoint {
        let angle = degrees * .pi / 180
        let length: CGFloat = 125
        return CGPoint(x: start.x + length * cos(angle) / imageSize.width,
                       y: start.y + length * sin(angle) / imageSize.height)
    }
}
