import CoreGraphics
import Testing
@testable import plonk

struct PinnedShotGeometryTests {
    private let area = CGRect(x: -1000, y: 30, width: 1000, height: 750)

    @Test func initialPlacementUsesSelectionTopLeftAtOriginalSize() {
        let source = CGRect(x: -600, y: 200, width: 240, height: 150)
        let geometry = PinnedShotGeometry(originalSize: source.size, workArea: area)
        let placement = geometry.place(100, at: CGPoint(x: source.minX, y: source.maxY), anchor: .topLeft)
        #expect(placement.percent == 100)
        #expect(placement.frame == source)
    }

    @Test func largeSelectionFitsAtHighestAvailableStepAndMovesInsideWorkArea() {
        let geometry = PinnedShotGeometry(originalSize: CGSize(width: 1100, height: 800), workArea: area)
        let placement = geometry.place(100, at: CGPoint(x: -1010, y: 820), anchor: .topLeft)
        #expect(placement.percent == 90)
        #expect(placement.frame == CGRect(x: -1000, y: 60, width: 990, height: 720))
    }

    @Test func minimumKeepsShortSideAtLeastTwelvePointsWhenPossible() {
        let geometry = PinnedShotGeometry(originalSize: CGSize(width: 200, height: 55), workArea: area)
        #expect(geometry.limits.lowerBound == 30)

        let narrow = PinnedShotGeometry(originalSize: CGSize(width: 1100, height: 12), workArea: area)
        #expect(narrow.limits == 90...90)
    }

    @Test func shrinkingAndGrowingAtPointerPreservesTheLocationInTheImage() {
        let geometry = PinnedShotGeometry(originalSize: CGSize(width: 200, height: 150), workArea: area)
        let frame = CGRect(x: -700, y: 330, width: 200, height: 150)
        let pointer = CGPoint(x: -650, y: 420)
        let anchor = PinnedShotGeometry.Anchor(pointer: pointer, in: frame)
        let placed = geometry.place(110, at: pointer, anchor: anchor).frame
        #expect(placed.minX == -705)
        #expect(placed.minY == 321)
        #expect(abs(placed.width - 220) < 0.001)
        #expect(abs(placed.height - 165) < 0.001)
    }

    @Test func presetsMaintainTheCurrentCenterAndResizeKeepsTopLeft() {
        let geometry = PinnedShotGeometry(originalSize: CGSize(width: 200, height: 150), workArea: area)
        let center = CGPoint(x: -500, y: 430)
        let preset = geometry.place(150, at: center, anchor: .center)
        #expect(preset.frame == CGRect(x: -650, y: 317.5, width: 300, height: 225))
        let topLeft = CGPoint(x: -600, y: 505)
        #expect(geometry.resizePercent(from: 100, current: 100, draggedBy: CGPoint(x: 10, y: -7.5)) == 100)
        let percent = geometry.resizePercent(from: 100, current: 100, draggedBy: CGPoint(x: 20, y: -15))
        let resized = geometry.place(percent, at: topLeft, anchor: .topLeft)
        #expect(resized.percent == 110)
        #expect(resized.frame.minX == topLeft.x && resized.frame.maxY == topLeft.y)
    }

    @Test func hoveringRequiresBothSidesToReachTheThreshold() {
        #expect(PinnedShotGeometry.showsControls(size: CGSize(width: 70, height: 70)))
        #expect(!PinnedShotGeometry.showsControls(size: CGSize(width: 69, height: 70)))
        #expect(!PinnedShotGeometry.showsControls(size: CGSize(width: 70, height: 69)))
    }

    @Test func edgeControlsTouchThePictureAndStayVisible() throws {
        let rowSize = CGSize(width: 156, height: 32)
        let atTop = CGRect(x: -1000, y: 710, width: 70, height: 70)
        let atBottom = CGRect(x: -70, y: 30, width: 70, height: 70)
        let topRow = try #require(PinnedShotGeometry.controlRow(around: atTop, in: area, size: rowSize))
        let bottomRow = try #require(PinnedShotGeometry.controlRow(around: atBottom, in: area, size: rowSize))
        #expect(topRow.maxY == atTop.minY && area.contains(topRow))
        #expect(bottomRow.minY == atBottom.maxY && area.contains(bottomRow))
        let atLeft = CGRect(x: -1000, y: 300, width: 70, height: 120)
        let sideRow = try #require(PinnedShotGeometry.controlRow(around: atLeft, in: area, size: rowSize))
        #expect(sideRow.minY == atLeft.maxY && area.contains(sideRow))
        #expect(PinnedShotGeometry.controlRow(around: atTop.offsetBy(dx: 100, dy: -100),
                                              in: area, size: rowSize) == nil)
    }

}
