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

    @Test func edgeStopsAtOnePixelAndReturnsWithoutMovingTheOppositeSide() {
        var history = drawing(.rectangle)
        let middle = CGPoint(x: 192, y: 64)
        #expect(history.beginEdit(at: middle, size: view, viewport: pixels) == true)
        history.end(at: CGPoint(x: 0.75, y: 0.5))
        #expect(history.beginEdit(at: middle, size: view, viewport: pixels) == true)
        history.drag(to: .zero, constrainedIn: pixels.size)
        #expect(history.live?.boundingRect(in: pixels.size) == CGRect(x: 128, y: 64, width: 1, height: 128))
        history.end(at: CGPoint(x: 0.5, y: 0.125), constrainedIn: pixels.size)
        #expect(history.annotations.first?.points == [start, CGPoint(x: 0.5, y: 0.75)])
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

    @Test(arguments: [Annotation.Kind.pen, .highlight])
    func strokeBoundsIncludeAllSamplesButOnlyInkCanMove(_ kind: Annotation.Kind) throws {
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
