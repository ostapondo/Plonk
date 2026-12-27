import SwiftUI
import Testing

@testable import plonk

struct AnnotationEditTests {
    private let view = CGSize(width: 256, height: 128)
    private let pixels = CGRect(x: 0, y: 0, width: 512, height: 256)
    private let start = CGPoint(x: 0.25, y: 0.25)
    private let end = CGPoint(x: 0.75, y: 0.75)

    private func drawing(_ kind: Annotation.Kind, width: Double = 0.03125) -> AnnotationInteraction {
        var interaction = AnnotationInteraction()
        interaction.begin(kind, at: start, color: 3, width: width)
        interaction.end(at: end)
        return interaction
    }

    @Test(arguments: [Annotation.Kind.rectangle, .ellipse, .regionHighlight])
    func eightHandlesUseCenterLinesAndShiftTracksTheOriginalRatio(_ kind: Annotation.Kind) throws {
        var interaction = drawing(kind)
        let original = try #require(interaction.annotations.first)
        #expect(interaction.selectedID == original.id)
        let controls = ShapeControls(original, size: view, viewport: pixels)
        #expect(controls.outline == CGRect(x: 64, y: 32, width: 128, height: 64))
        #expect(controls.handles.count == 8)
        let middle = CGPoint(x: 192, y: 64)
        #expect(interaction.beginEdit(at: middle, size: view, viewport: pixels) == true)
        interaction.end(at: CGPoint(x: 0.75, y: 0.5))
        #expect(interaction.beginEdit(at: CGPoint(x: 192, y: 96), size: view, viewport: pixels) == true)
        let target = CGPoint(x: 0.875, y: 0.75)
        interaction.drag(to: target)
        #expect(interaction.live?.points == [start, target])
        #expect(interaction.updateShiftConstraint(in: pixels.size) == true)
        #expect(interaction.live?.points == [start, CGPoint(x: 0.875, y: 0.875)])
        #expect(interaction.updateShiftConstraint(in: nil) == true)
        #expect(interaction.live?.points == [start, target])
        interaction.end(at: target, constrainedIn: pixels.size)
        let after = try #require(interaction.annotations.first)
        #expect(after.points == [start, CGPoint(x: 0.875, y: 0.875)])
        #expect(after.id == original.id && after.width == original.width && after.colorIndex == original.colorIndex)
        interaction.undo()
        #expect(interaction.annotations == [original])
        interaction.redo()
        #expect(interaction.annotations == [after])
    }

    @Test func allEightHandlesKeepTheOppositeCoordinatesOnAReverseDrag() throws {
        for x in [64, 128, 192] {
            for y in [32, 64, 96] where x != 128 || y != 64 {
                var interaction = AnnotationInteraction()
                interaction.begin(.rectangle, at: CGPoint(x: 0.75, y: 0.25), color: 0, width: 0.01)
                interaction.end(at: CGPoint(x: 0.25, y: 0.75))
                #expect(interaction.beginEdit(at: CGPoint(x: 64, y: 64), size: view, viewport: pixels) == true)
                interaction.cancel()
                #expect(interaction.beginEdit(at: CGPoint(x: x, y: y), size: view, viewport: pixels) == true)
                interaction.end(at: CGPoint(x: CGFloat(x + 16) / view.width, y: CGFloat(y + 8) / view.height))
                let rect = try #require(interaction.annotations.first?.boundingRect(in: view))
                #expect(rect.minX == (x == 64 ? 80 : 64))
                #expect(rect.maxX == (x == 192 ? 208 : 192))
                #expect(rect.minY == (y == 32 ? 40 : 32))
                #expect(rect.maxY == (y == 96 ? 104 : 96))
            }
        }
    }

    @Test(arguments: [false, true], [false, true])
    func edgesCrossAndReturnWithoutMovingTheOppositeSide(vertical: Bool, movesMaxEdge: Bool) throws {
        let viewport = CGRect(x: 0, y: 0, width: 400, height: 400)
        func point(_ edge: CGFloat) -> CGPoint {
            vertical ? CGPoint(x: 175, y: edge) : CGPoint(x: edge, y: 175)
        }
        func dragPoint(_ edge: CGFloat) -> CGPoint { ImageFit.unitPoint(point(edge), in: viewport) }
        var interaction = AnnotationInteraction()
        interaction.begin(.rectangle, at: start, color: 0, width: 0.01)
        interaction.end(at: CGPoint(x: 0.625, y: 0.625))
        let original = try #require(interaction.selectedMark)
        #expect(
            interaction.beginEdit(at: point(movesMaxEdge ? 250 : 100), size: viewport.size, viewport: viewport) == true)

        interaction.drag(to: dragPoint(movesMaxEdge ? 100 : 250))
        let atAnchor = try #require(interaction.live?.boundingRect(in: viewport.size))
        #expect(abs((vertical ? atAnchor.height : atAnchor.width) - 1) < 0.0001)

        let cross = dragPoint(movesMaxEdge ? 50 : 300)
        let lowerEdge = movesMaxEdge ? 50.0 : 250.0
        let crossedRect =
            vertical
            ? CGRect(x: 100, y: lowerEdge, width: 150, height: 50)
            : CGRect(x: lowerEdge, y: 100, width: 50, height: 150)
        interaction.drag(to: cross)
        #expect(interaction.live?.boundingRect(in: viewport.size) == crossedRect)
        interaction.drag(to: dragPoint(175))
        let returnedEdge = movesMaxEdge ? 100.0 : 175.0
        let returnedRect =
            vertical
            ? CGRect(x: 100, y: returnedEdge, width: 150, height: 75)
            : CGRect(x: returnedEdge, y: 100, width: 75, height: 150)
        #expect(interaction.live?.boundingRect(in: viewport.size) == returnedRect)
        interaction.end(at: cross)
        #expect(interaction.selectedMark?.boundingRect(in: viewport.size) == crossedRect)
        interaction.undo()
        #expect(interaction.selectedMark == original)
        interaction.redo()
        #expect(interaction.selectedMark?.boundingRect(in: viewport.size) == crossedRect)
    }

    @Test func cornerKeepsItsRatioAcrossOneOrBothAxesWithShift() {
        var interaction = drawing(.ellipse)
        #expect(interaction.beginEdit(at: CGPoint(x: 192, y: 96), size: view, viewport: pixels) == true)
        let acrossX = CGPoint(x: 0.125, y: 0.625)
        interaction.drag(to: acrossX)
        #expect(interaction.live?.points == [start, acrossX])
        #expect(interaction.updateShiftConstraint(in: pixels.size) == true)
        #expect(interaction.live?.points == [start, CGPoint(x: 0.125, y: 0.375)])
        interaction.end(at: CGPoint(x: 0.125, y: 0.0625), constrainedIn: pixels.size)
        #expect(interaction.selectedMark?.points == [start, CGPoint(x: 0.0625, y: 0.0625)])
    }

    @Test(arguments: [Annotation.Kind.arrow, .line])
    func endpointsCanCrossButCoincidenceOrReturningToStartPreservesRedo(_ kind: Annotation.Kind) {
        var interaction = drawing(kind)
        #expect(interaction.beginEdit(at: CGPoint(x: 128, y: 64), size: view, viewport: pixels) == true)
        interaction.end(at: CGPoint(x: 0.5, y: 0.5))
        let reversed = CGPoint(x: 0.125, y: 0.125)
        #expect(interaction.beginEdit(at: CGPoint(x: 192, y: 96), size: view, viewport: pixels) == true)
        interaction.end(at: reversed)
        #expect(interaction.annotations.first?.points == [start, reversed])
        interaction.undo()
        for release in [start, end] {
            #expect(interaction.beginEdit(at: CGPoint(x: 192, y: 96), size: view, viewport: pixels) == true)
            interaction.drag(to: reversed)
            interaction.end(at: release)
            #expect(interaction.canRedo)
            #expect(interaction.annotations.first?.points == [start, end])
        }
        #expect(interaction.beginEdit(at: CGPoint(x: 64, y: 32), size: view, viewport: pixels) == true)
        interaction.end(at: reversed)
        #expect(!interaction.canRedo)
        #expect(interaction.annotations.first?.points == [reversed, end])
    }

    @Test(arguments: [Annotation.Kind.arrow, .line], [0, 1])
    func shiftSnapsTheDraggedEndpointAroundTheFixedEndpoint(_ kind: Annotation.Kind, _ index: Int) throws {
        var interaction = drawing(kind)
        let original = try #require(interaction.selectedMark)
        let moving = original.points[index]
        let fixed = original.points[1 - index]
        let grip = CGPoint(x: moving.x * view.width, y: moving.y * view.height)
        let pointer = CGPoint(x: fixed.x + 0.125, y: fixed.y + 0.125)
        #expect(interaction.beginEdit(at: grip, size: view, viewport: pixels) == true)
        interaction.drag(to: pointer)
        #expect(interaction.live?.points[index] == pointer)
        #expect(interaction.updateShiftConstraint(in: pixels.size) == true)

        let snapped = try #require(interaction.live)
        let endpoint = snapped.points[index]
        let dx = (endpoint.x - fixed.x) * pixels.width
        let dy = (endpoint.y - fixed.y) * pixels.height
        #expect(snapped.points[1 - index] == fixed)
        #expect(abs(atan2(dy, dx) - .pi / 6) < 1e-10)
        #expect(abs(hypot(dx, dy) - hypot(pixels.width / 8, pixels.height / 8)) < 1e-10)

        #expect(interaction.updateShiftConstraint(in: nil) == true)
        #expect(interaction.live?.points[index] == pointer)
        interaction.end(at: pointer, constrainedIn: pixels.size)
        #expect(interaction.annotations == [snapped])
        interaction.undo()
        #expect(interaction.annotations == [original])
    }

    @Test(arguments: [Annotation.Kind.pen, .highlight])
    func strokeBoundsIncludeAllSamplesAndOnlyInkSelects(_ kind: Annotation.Kind) throws {
        var interaction = AnnotationInteraction()
        interaction.begin(kind, at: start, color: 1, width: 0.03125)
        interaction.drag(to: CGPoint(x: 0.25, y: 0.75))
        interaction.drag(to: end)
        interaction.end(at: CGPoint(x: 0.75, y: 0.25))
        let mark = try #require(interaction.annotations.first)
        #expect(interaction.selectedID == nil)
        let controls = ShapeControls(mark, size: view, viewport: pixels)
        #expect(controls.handles.isEmpty)
        #expect(controls.outline == CGRect(x: 60, y: 28, width: 136, height: 72))
        #expect(interaction.beginEdit(at: CGPoint(x: 128, y: 64), size: view, viewport: pixels) == false)
        #expect(interaction.beginEdit(at: CGPoint(x: 67, y: 64), size: view, viewport: pixels) == true)
        interaction.end(at: CGPoint(x: 99.0 / 256, y: 0.625))
        #expect(interaction.annotations[0].points == mark.points.map { CGPoint(x: $0.x + 0.125, y: $0.y + 0.125) })
        let edge = (144...150).map { CGPoint(x: $0, y: 44) }
        #expect(edge.contains { interaction.hitTest.hit(at: $0, size: view, viewport: pixels) != nil })
    }

    @Test func aDrawingToolStartsInsideARegionHighlightAndGrabsItOnlyByItsEdge() {
        var interaction = drawing(.regionHighlight, width: 0)
        let inside = CGPoint(x: 100, y: 60)
        #expect(interaction.selectedID != nil)
        #expect(interaction.beginEdit(at: inside, size: view, viewport: pixels, drawing: true) == false)
        #expect(interaction.beginEdit(at: CGPoint(x: 100, y: 94), size: view, viewport: pixels, drawing: true) == true)
        interaction.cancel()
        interaction.select(nil)
        #expect(interaction.beginEdit(at: inside, size: view, viewport: pixels) == true)
    }

    @Test func selectedEllipseMovesFromTheOutlineOutsideItsInk() throws {
        var interaction = drawing(.ellipse, width: 0.01)
        let original = try #require(interaction.selectedMark)
        let controls = ShapeControls(original, size: view, viewport: pixels)
        let edgePoints = (80...92).map { CGPoint(x: $0, y: 32) }
        let edge = try #require(edgePoints.first(where: controls.containsOutline))
        let gap = try #require(edgePoints.first { !controls.containsOutline($0) })
        #expect(interaction.hitTest.frontMark(at: edge, size: view, viewport: pixels) == nil)
        #expect(interaction.hitTest.hit(at: gap, size: view, viewport: pixels) == nil)
        #expect(interaction.hitTest.hit(at: CGPoint(x: 128, y: 64), size: view, viewport: pixels) == nil)
        #expect(interaction.beginEdit(at: edge, size: view, viewport: pixels) == true)
        interaction.end(at: CGPoint(x: (edge.x + 32) / view.width, y: 48.0 / 128))
        #expect(interaction.selectedMark?.points == [CGPoint(x: 0.375, y: 0.375), CGPoint(x: 0.875, y: 0.875)])
        interaction.undo()
        #expect(interaction.selectedMark == original)
        interaction.select(nil)
        #expect(interaction.beginEdit(at: edge, size: view, viewport: pixels) == false)
    }

    @Test func drawnStrokeTakesPriorityOverTheSelectedShapesOutline() throws {
        var interaction = AnnotationInteraction()
        interaction.begin(.line, at: CGPoint(x: 0.25, y: 0.25), color: 0, width: 0.01)
        interaction.end(at: CGPoint(x: 0.5, y: 0.25))
        interaction.begin(.ellipse, at: start, color: 0, width: 0.01)
        interaction.end(at: end)
        let ellipse = try #require(interaction.selectedMark)
        let controls = ShapeControls(ellipse, size: view, viewport: pixels)
        let overlap = try #require((80...92).map { CGPoint(x: $0, y: 32) }.first(where: controls.containsOutline))
        #expect(
            interaction.hitTest.hit(at: overlap, size: view, viewport: pixels)?.mark == interaction.annotations.first)
        #expect(interaction.beginEdit(at: overlap, size: view, viewport: pixels) == true)
        interaction.end(at: CGPoint(x: overlap.x / view.width, y: 0.375))
        #expect(interaction.annotations.first?.points == [CGPoint(x: 0.25, y: 0.375), CGPoint(x: 0.5, y: 0.375)])
        #expect(interaction.annotations.last == ellipse)
    }

    @Test func arrowWingsAreSelectableOutsideTheShaft() {
        var interaction = AnnotationInteraction()
        interaction.begin(.arrow, at: CGPoint(x: 0.25, y: 0.5), color: 0, width: 0.03125)
        interaction.end(at: CGPoint(x: 0.75, y: 0.5))
        #expect(interaction.beginEdit(at: CGPoint(x: 170, y: 78), size: view, viewport: pixels) == true)
        interaction.end(at: CGPoint(x: 186.0 / 256, y: 78.0 / 128))
        #expect(interaction.annotations[0].points == [CGPoint(x: 0.3125, y: 0.5), CGPoint(x: 0.8125, y: 0.5)])
        #expect(interaction.beginEdit(at: CGPoint(x: 170, y: 78), size: view, viewport: pixels) == false)
    }

    @Test func topStrokeWinsExceptUnderASelectedHandleAndBlankSpaceClearsSelection() throws {
        var interaction = drawing(.rectangle)
        let rect = try #require(interaction.annotations.first)
        interaction.begin(.ellipse, at: start, color: 0, width: 0.01)
        interaction.end(at: end)
        let top = try #require(interaction.annotations.last)
        let middle = CGPoint(x: 128, y: 32)
        #expect(interaction.beginEdit(at: middle, size: view, viewport: pixels) == true)
        #expect(interaction.selectedID == top.id)
        interaction.cancel()
        #expect(interaction.beginEdit(at: CGPoint(x: 128, y: 64), size: view, viewport: pixels) == false)
        #expect(interaction.selectedID == nil)
        #expect(interaction.beginEdit(at: CGPoint(x: 75, y: 32), size: view, viewport: pixels) == true)
        interaction.cancel()
        #expect(interaction.beginEdit(at: middle, size: view, viewport: pixels) == true)
        #expect(interaction.selectedID == rect.id)
        interaction.end(at: CGPoint(x: 0.5, y: 0.125))
        #expect(interaction.annotations.last == top)
        var crop = interaction.history.rebased(to: CGRect(x: 0.25, y: 0.25, width: 0.5, height: 0.5))
        #expect(crop.annotations[0].points.first == CGPoint(x: 0, y: -0.25))
        crop.undo()
        #expect(crop.annotations[0].points.first == .zero)
        crop.redo()
        #expect(crop.annotations[0].points.first == CGPoint(x: 0, y: -0.25))
    }
}
