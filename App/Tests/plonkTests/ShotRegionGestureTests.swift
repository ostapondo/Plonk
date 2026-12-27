import CoreGraphics
import Testing

@testable import plonk

struct ShotRegionGestureTests {
    @Test func windowOnlyRequestIgnoresRegionAndDesktopGestures() {
        var window = ShotRegionGesture(start: .zero, target: .window(7), allowsRegion: false)
        window.update(to: CGPoint(x: 20, y: 30))
        #expect(!window.isDragging)
        #expect(window.finish(at: .zero, target: .window(7)) == .waiting)
        var desktop = ShotRegionGesture(start: .zero, target: .desktop, allowsRegion: false)
        #expect(desktop.finish(at: .zero, target: .desktop) == .waiting)
        var click = ShotRegionGesture(start: .zero, target: .window(7), allowsRegion: false)
        #expect(click.finish(at: .zero, target: .window(7)) == .window(7))
    }

    @Test func aPressWithoutMovementIsAClick() {
        var desktop = ShotRegionGesture(start: CGPoint(x: 10, y: 10), target: .desktop)
        desktop.update(to: CGPoint(x: 10, y: 10))
        #expect(!desktop.isDragging)
        var window = ShotRegionGesture(start: CGPoint(x: 10, y: 10), target: .window(1))
        window.update(to: CGPoint(x: 10, y: 10))
        #expect(!window.isDragging)
    }

    @Test func anyMovementOffAWindowStartsADrag() {
        var gesture = ShotRegionGesture(start: CGPoint(x: 10, y: 10), target: .desktop)
        gesture.update(to: CGPoint(x: 10.5, y: 10))
        #expect(gesture.isDragging)
    }

    @Test func onAWindowADragNeedsFourPoints() {
        var gesture = ShotRegionGesture(start: CGPoint(x: 10, y: 10), target: .window(1))
        gesture.update(to: CGPoint(x: 13, y: 12))
        #expect(!gesture.isDragging)
        gesture.update(to: CGPoint(x: 14, y: 10))
        #expect(gesture.isDragging)
    }

    @Test func dragDistanceOnAWindowIsMeasuredFromTheStart() {
        var gesture = ShotRegionGesture(start: CGPoint(x: 10, y: 10), target: .window(1))
        gesture.update(to: CGPoint(x: 13, y: 10))
        gesture.update(to: CGPoint(x: 10, y: 13))
        #expect(!gesture.isDragging)
        gesture.update(to: CGPoint(x: 13, y: 14))
        #expect(gesture.isDragging)
    }

    @Test func endTracksThePointerAndADragNeverReverts() {
        var gesture = ShotRegionGesture(start: CGPoint(x: 10, y: 10), target: .window(1))
        #expect(gesture.end == gesture.start)
        gesture.update(to: CGPoint(x: 40, y: 30))
        #expect(gesture.end == CGPoint(x: 40, y: 30))
        gesture.update(to: CGPoint(x: 11, y: 10))
        #expect(gesture.isDragging)
        #expect(gesture.end == CGPoint(x: 11, y: 10))
        #expect(gesture.start == CGPoint(x: 10, y: 10))
    }

    @Test func threePointMovementWithinTheSameWindowConfirmsIt() {
        var gesture = ShotRegionGesture(start: .zero, target: .window(1))
        let result = gesture.finish(at: CGPoint(x: 1.8, y: 2.4), target: .window(1))
        #expect(result == .window(1))
    }

    @Test func fourPointDiagonalMovementCreatesARegion() {
        var gesture = ShotRegionGesture(start: .zero, target: .window(1))
        let result = gesture.finish(at: CGPoint(x: 2.4, y: 3.2), target: .window(1))
        #expect(result == .region)
    }

    @Test func returningWithinTheThresholdKeepsTheRegionDrag() {
        let start = CGPoint(x: 20, y: 30)
        let release = CGPoint(x: 21, y: 32)
        var gesture = ShotRegionGesture(start: start, target: .window(1))
        gesture.update(to: CGPoint(x: 23, y: 34))
        let result = gesture.finish(at: release, target: .window(1))
        #expect(result == .region)
        #expect(gesture.start == start)
        #expect(gesture.end == release)
    }

    @Test func releasingOverADifferentWindowReturnsToWaiting() {
        var gesture = ShotRegionGesture(start: .zero, target: .window(1))
        let result = gesture.finish(at: CGPoint(x: 1, y: 1), target: .window(2))
        #expect(result == .waiting)
    }

    @Test func releasingOverTheDesktopDoesNotConfirmThePressedWindow() {
        var gesture = ShotRegionGesture(start: .zero, target: .window(1))
        let result = gesture.finish(at: CGPoint(x: 1, y: 1), target: .desktop)
        #expect(result == .waiting)
    }

    @Test func unselectableWindowClickReturnsToWaiting() {
        var gesture = ShotRegionGesture(start: .zero, target: .blocked)
        let result = gesture.finish(at: .zero, target: .blocked)
        #expect(result == .waiting)
    }

    @Test func draggingFromAnUnselectableWindowUsesTheSameThreshold() {
        var gesture = ShotRegionGesture(start: .zero, target: .blocked)
        gesture.update(to: CGPoint(x: 1.8, y: 2.4))
        #expect(!gesture.isDragging)
        let result = gesture.finish(at: CGPoint(x: 2.4, y: 3.2), target: .blocked)
        #expect(result == .region)
    }

    @Test func exposedDesktopClickConfirmsTheDisplay() {
        var gesture = ShotRegionGesture(start: .zero, target: .desktop)
        let result = gesture.finish(at: .zero, target: .desktop)
        #expect(result == .display)
    }

    @Test func draggingOnTheDesktopDoesNotRequireTheWindowThreshold() {
        var gesture = ShotRegionGesture(start: .zero, target: .desktop)
        let result = gesture.finish(at: CGPoint(x: 1, y: 1), target: .desktop)
        #expect(result == .region)
    }

    @Test func shiftDragAndReturnNeverCreateARegionOrToggleAWindow() {
        var gesture = ShotRegionGesture(start: .zero, target: .window(1), extending: true)
        gesture.update(to: CGPoint(x: 2.4, y: 3.2))
        #expect(!gesture.isDragging)
        #expect(gesture.finish(at: .zero, target: .window(1)) == .waiting)
    }

    @Test func shiftIgnoresDesktopAndBlockedClicks() {
        for target in [ShotWindowTargets.Target.desktop, .blocked] {
            var gesture = ShotRegionGesture(start: .zero, target: target, extending: true)
            #expect(gesture.finish(at: .zero, target: target) == .waiting)
        }
    }
}
