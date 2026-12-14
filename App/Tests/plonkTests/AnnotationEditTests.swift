import SwiftUI
import Testing
@testable import plonk

struct AnnotationEditTests {
    private let view = CGSize(width: 256, height: 128)
    private let pixels = CGRect(x: 0, y: 0, width: 512, height: 256)
    private let start = CGPoint(x: 0.25, y: 0.25)
    private let end = CGPoint(x: 0.75, y: 0.75)

    private func drawing(_ kind: Annotation.Kind, width: Double = 0.03125) -> AnnotationHistory {
        var history = AnnotationHistory()
        history.begin(kind, at: start, color: 3, width: width)
        history.end(at: end)
        return history
    }

    @Test(arguments: [Annotation.Kind.rectangle, .ellipse, .regionHighlight])
    func eightHandlesUseCenterLinesAndShiftTracksTheOriginalRatio(_ kind: Annotation.Kind) throws {
        var history = drawing(kind)
        let original = try #require(history.annotations.first)
        #expect(history.selectedShape == original.id)
        let controls = ShapeControls(original, size: view, viewport: pixels)
        #expect(controls.outline == CGRect(x: 64, y: 32, width: 128, height: 64))
        #expect(controls.handles.count == 8)
        let middle = CGPoint(x: 192, y: 64)
        #expect(history.beginEdit(at: middle, size: view, viewport: pixels) == true)
        history.end(at: CGPoint(x: 0.75, y: 0.5))
        #expect(history.beginEdit(at: CGPoint(x: 192, y: 96), size: view, viewport: pixels) == true)
        let target = CGPoint(x: 0.875, y: 0.75)
        history.drag(to: target)
        #expect(history.live?.points == [start, target])
        #expect(history.updateShiftConstraint(in: pixels.size) == true)
        #expect(history.live?.points == [start, CGPoint(x: 0.875, y: 0.875)])
        #expect(history.updateShiftConstraint(in: nil) == true)
        #expect(history.live?.points == [start, target])
        history.end(at: target, constrainedIn: pixels.size)
        let after = try #require(history.annotations.first)
        #expect(after.points == [start, CGPoint(x: 0.875, y: 0.875)])
        #expect(after.id == original.id && after.width == original.width && after.colorIndex == original.colorIndex)
        history.undo()
        #expect(history.annotations == [original])
        history.redo()
        #expect(history.annotations == [after])
    }

    @Test func allEightHandlesKeepTheOppositeCoordinatesOnAReverseDrag() throws {
        for x in [64, 128, 192] {
            for y in [32, 64, 96] where x != 128 || y != 64 {
                var history = AnnotationHistory()
                history.begin(.rectangle, at: CGPoint(x: 0.75, y: 0.25), color: 0, width: 0.01)
                history.end(at: CGPoint(x: 0.25, y: 0.75))
                #expect(history.beginEdit(at: CGPoint(x: 64, y: 64), size: view, viewport: pixels) == true)
                history.cancel()
                #expect(history.beginEdit(at: CGPoint(x: x, y: y), size: view, viewport: pixels) == true)
                history.end(at: CGPoint(x: CGFloat(x + 16) / view.width, y: CGFloat(y + 8) / view.height))
                let rect = try #require(history.annotations.first?.boundingRect(in: view))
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
        var history = AnnotationHistory()
        history.begin(.rectangle, at: start, color: 0, width: 0.01)
        history.end(at: CGPoint(x: 0.625, y: 0.625))
        let original = try #require(history.selectedMark)
        #expect(history.beginEdit(at: point(movesMaxEdge ? 250 : 100), size: viewport.size, viewport: viewport) == true)

        history.drag(to: dragPoint(movesMaxEdge ? 100 : 250))
        let atAnchor = try #require(history.live?.boundingRect(in: viewport.size))
        #expect(abs((vertical ? atAnchor.height : atAnchor.width) - 1) < 0.0001)

        let cross = dragPoint(movesMaxEdge ? 50 : 300)
        let lowerEdge = movesMaxEdge ? 50.0 : 250.0
        let crossedRect = vertical ? CGRect(x: 100, y: lowerEdge, width: 150, height: 50)
            : CGRect(x: lowerEdge, y: 100, width: 50, height: 150)
        history.drag(to: cross)
        #expect(history.live?.boundingRect(in: viewport.size) == crossedRect)
        history.drag(to: dragPoint(175))
        let returnedEdge = movesMaxEdge ? 100.0 : 175.0
        let returnedRect = vertical ? CGRect(x: 100, y: returnedEdge, width: 150, height: 75)
            : CGRect(x: returnedEdge, y: 100, width: 75, height: 150)
        #expect(history.live?.boundingRect(in: viewport.size) == returnedRect)
        history.end(at: cross)
        #expect(history.selectedMark?.boundingRect(in: viewport.size) == crossedRect)
        history.undo()
        #expect(history.selectedMark == original)
        history.redo()
        #expect(history.selectedMark?.boundingRect(in: viewport.size) == crossedRect)
    }

    @Test func cornerKeepsItsRatioAcrossOneOrBothAxesWithShift() {
        var history = drawing(.ellipse)
        #expect(history.beginEdit(at: CGPoint(x: 192, y: 96), size: view, viewport: pixels) == true)
        let acrossX = CGPoint(x: 0.125, y: 0.625)
        history.drag(to: acrossX)
        #expect(history.live?.points == [start, acrossX])
        #expect(history.updateShiftConstraint(in: pixels.size) == true)
        #expect(history.live?.points == [start, CGPoint(x: 0.125, y: 0.375)])
        history.end(at: CGPoint(x: 0.125, y: 0.0625), constrainedIn: pixels.size)
        #expect(history.selectedMark?.points == [start, CGPoint(x: 0.0625, y: 0.0625)])
    }

    @Test(arguments: [Annotation.Kind.arrow, .line])
    func endpointsCanCrossButCoincidenceOrReturningToStartPreservesRedo(_ kind: Annotation.Kind) {
        var history = drawing(kind)
        #expect(history.beginEdit(at: CGPoint(x: 128, y: 64), size: view, viewport: pixels) == true)
        history.end(at: CGPoint(x: 0.5, y: 0.5))
        let reversed = CGPoint(x: 0.125, y: 0.125)
        #expect(history.beginEdit(at: CGPoint(x: 192, y: 96), size: view, viewport: pixels) == true)
        history.end(at: reversed)
        #expect(history.annotations.first?.points == [start, reversed])
        history.undo()
        for release in [start, end] {
            #expect(history.beginEdit(at: CGPoint(x: 192, y: 96), size: view, viewport: pixels) == true)
            history.drag(to: reversed)
            history.end(at: release)
            #expect(history.canRedo)
            #expect(history.annotations.first?.points == [start, end])
        }
        #expect(history.beginEdit(at: CGPoint(x: 64, y: 32), size: view, viewport: pixels) == true)
        history.end(at: reversed)
        #expect(!history.canRedo)
        #expect(history.annotations.first?.points == [reversed, end])
    }

    @Test(arguments: [Annotation.Kind.arrow, .line], [0, 1])
    func shiftSnapsTheDraggedEndpointAroundTheFixedEndpoint(_ kind: Annotation.Kind, _ index: Int) throws {
        var history = drawing(kind)
        let original = try #require(history.selectedMark)
        let moving = original.points[index]
        let fixed = original.points[1 - index]
        let grip = CGPoint(x: moving.x * view.width, y: moving.y * view.height)
        let pointer = CGPoint(x: fixed.x + 0.125, y: fixed.y + 0.125)
        #expect(history.beginEdit(at: grip, size: view, viewport: pixels) == true)
        history.drag(to: pointer)
        #expect(history.live?.points[index] == pointer)
        #expect(history.updateShiftConstraint(in: pixels.size) == true)

        let snapped = try #require(history.live)
        let endpoint = snapped.points[index]
        let dx = (endpoint.x - fixed.x) * pixels.width
        let dy = (endpoint.y - fixed.y) * pixels.height
        #expect(snapped.points[1 - index] == fixed)
        #expect(abs(atan2(dy, dx) - .pi / 6) < 1e-10)
        #expect(abs(hypot(dx, dy) - hypot(pixels.width / 8, pixels.height / 8)) < 1e-10)

        #expect(history.updateShiftConstraint(in: nil) == true)
        #expect(history.live?.points[index] == pointer)
        history.end(at: pointer, constrainedIn: pixels.size)
        #expect(history.annotations == [snapped])
        history.undo()
        #expect(history.annotations == [original])
    }

    @Test(arguments: [Annotation.Kind.pen, .highlight])
    func strokeBoundsIncludeAllSamplesAndOnlyInkSelects(_ kind: Annotation.Kind) throws {
        var history = AnnotationHistory()
        history.begin(kind, at: start, color: 1, width: 0.03125)
        history.drag(to: CGPoint(x: 0.25, y: 0.75))
        history.drag(to: end)
        history.end(at: CGPoint(x: 0.75, y: 0.25))
        let mark = try #require(history.annotations.first)
        #expect(history.selectedShape == nil)
        let controls = ShapeControls(mark, size: view, viewport: pixels)
        #expect(controls.handles.isEmpty)
        #expect(controls.outline == CGRect(x: 60, y: 28, width: 136, height: 72))
        #expect(history.beginEdit(at: CGPoint(x: 128, y: 64), size: view, viewport: pixels) == false)
        #expect(history.beginEdit(at: CGPoint(x: 67, y: 64), size: view, viewport: pixels) == true)
        history.end(at: CGPoint(x: 99.0 / 256, y: 0.625))
        #expect(history.annotations[0].points == mark.points.map { CGPoint(x: $0.x + 0.125, y: $0.y + 0.125) })
        let edge = (144...150).map { CGPoint(x: $0, y: 44) }
        #expect(edge.contains { history.editHit(at: $0, size: view, viewport: pixels) != nil })
    }

    @Test func selectedEllipseMovesFromTheOutlineOutsideItsInk() throws {
        var history = drawing(.ellipse, width: 0.01)
        let original = try #require(history.selectedMark)
        let controls = ShapeControls(original, size: view, viewport: pixels)
        let edgePoints = (80...92).map { CGPoint(x: $0, y: 32) }
        let edge = try #require(edgePoints.first(where: controls.containsOutline))
        let gap = try #require(edgePoints.first { !controls.containsOutline($0) })
        #expect(!ShapeControls.contains(edge, in: original, size: view, viewport: pixels))
        #expect(history.editHit(at: gap, size: view, viewport: pixels) == nil)
        #expect(history.editHit(at: CGPoint(x: 128, y: 64), size: view, viewport: pixels) == nil)
        #expect(history.beginEdit(at: edge, size: view, viewport: pixels) == true)
        history.end(at: CGPoint(x: (edge.x + 32) / view.width, y: 48.0 / 128))
        #expect(history.selectedMark?.points == [CGPoint(x: 0.375, y: 0.375), CGPoint(x: 0.875, y: 0.875)])
        history.undo()
        #expect(history.selectedMark == original)
        history.deselectShape()
        #expect(history.beginEdit(at: edge, size: view, viewport: pixels) == false)
    }

    @Test func drawnStrokeTakesPriorityOverTheSelectedShapesOutline() throws {
        var history = AnnotationHistory()
        history.begin(.line, at: CGPoint(x: 0.25, y: 0.25), color: 0, width: 0.01)
        history.end(at: CGPoint(x: 0.5, y: 0.25))
        history.begin(.ellipse, at: start, color: 0, width: 0.01)
        history.end(at: end)
        let ellipse = try #require(history.selectedMark)
        let controls = ShapeControls(ellipse, size: view, viewport: pixels)
        let overlap = try #require((80...92).map { CGPoint(x: $0, y: 32) }.first(where: controls.containsOutline))
        #expect(history.editHit(at: overlap, size: view, viewport: pixels)?.index == 0)
        #expect(history.beginEdit(at: overlap, size: view, viewport: pixels) == true)
        history.end(at: CGPoint(x: overlap.x / view.width, y: 0.375))
        #expect(history.annotations.first?.points == [CGPoint(x: 0.25, y: 0.375), CGPoint(x: 0.5, y: 0.375)])
        #expect(history.annotations.last == ellipse)
    }

    @Test func arrowWingsAreSelectableOutsideTheShaft() {
        var history = AnnotationHistory()
        history.begin(.arrow, at: CGPoint(x: 0.25, y: 0.5), color: 0, width: 0.03125)
        history.end(at: CGPoint(x: 0.75, y: 0.5))
        #expect(history.beginEdit(at: CGPoint(x: 170, y: 78), size: view, viewport: pixels) == true)
        history.end(at: CGPoint(x: 186.0 / 256, y: 78.0 / 128))
        #expect(history.annotations[0].points == [CGPoint(x: 0.3125, y: 0.5), CGPoint(x: 0.8125, y: 0.5)])
        #expect(history.beginEdit(at: CGPoint(x: 170, y: 78), size: view, viewport: pixels) == false)
    }

    @Test func topStrokeWinsExceptUnderASelectedHandleAndBlankSpaceClearsSelection() throws {
        var history = drawing(.rectangle)
        let rect = try #require(history.annotations.first)
        history.begin(.ellipse, at: start, color: 0, width: 0.01)
        history.end(at: end)
        let top = try #require(history.annotations.last)
        let middle = CGPoint(x: 128, y: 32)
        #expect(history.beginEdit(at: middle, size: view, viewport: pixels) == true)
        #expect(history.selectedShape == top.id)
        history.cancel()
        #expect(history.beginEdit(at: CGPoint(x: 128, y: 64), size: view, viewport: pixels) == false)
        #expect(history.selectedShape == nil)
        #expect(history.beginEdit(at: CGPoint(x: 75, y: 32), size: view, viewport: pixels) == true)
        history.cancel()
        #expect(history.beginEdit(at: middle, size: view, viewport: pixels) == true)
        #expect(history.selectedShape == rect.id)
        history.end(at: CGPoint(x: 0.5, y: 0.125))
        #expect(history.annotations.last == top)
        var crop = history.rebased(to: CGRect(x: 0.25, y: 0.25, width: 0.5, height: 0.5))
        #expect(crop.annotations[0].points.first == CGPoint(x: 0, y: -0.25))
        crop.undo()
        #expect(crop.annotations[0].points.first == .zero)
        crop.redo()
        #expect(crop.annotations[0].points.first == CGPoint(x: 0, y: -0.25))
    }
}
