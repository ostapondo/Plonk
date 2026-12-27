import AppKit
import Testing

@testable import plonk

@MainActor
struct ShotStepBubbleTests {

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
