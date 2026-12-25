import CoreGraphics
import Testing
@testable import plonk

@MainActor
struct QuickShotLayoutTests {
    private let area = CGRect(x: 14, y: 24, width: 700, height: 500)
    private let dimensions = CGSize(width: 107, height: 29)
    private let toolbar = CGSize(width: 460, height: 42)

    @Test func tooltipPrefersBelowTheToolbarAndCentersOnTheButton() {
        let toolbar = CGRect(x: 200, y: 140, width: 260, height: 42)
        let tip = QuickShotLayout.tooltip(size: CGSize(width: 92, height: 26), anchorX: 220,
                                          toolbar: toolbar, area: area)
        #expect(tip.midX == 220)
        #expect(tip.maxY == toolbar.minY - 6)
    }

    @Test func tooltipMovesAboveTheToolbarNearTheBottomRightCorner() {
        let toolbar = CGRect(x: area.maxX - 200, y: area.minY + 4, width: 196, height: 44)
        let tip = QuickShotLayout.tooltip(size: CGSize(width: 92, height: 26), anchorX: toolbar.maxX - 16,
                                          toolbar: toolbar, area: area)
        #expect(area.contains(tip))
        #expect(tip.maxX == area.maxX - 4)
        #expect(tip.minY == toolbar.maxY + 6)
    }

    @Test func controlsFollowTheSelectionWhenThereIsRoomBelow() {
        let selection = CGRect(x: 224, y: 85, width: 260, height: 110)
        let placement = QuickShotLayout.place(dimensions: dimensions, toolbar: toolbar,
                                              selection: selection, area: area)
        #expect(placement.dimensions.minX == selection.minX)
        #expect(placement.dimensions.maxY == selection.minY - 10)
        #expect(placement.toolbar.midX == selection.midX)
        #expect(placement.toolbar.minY - selection.maxY == QuickShotLayout.selectionToolbarGap)
    }

    @Test func pinButtonSitsOutsideTheTopRightSelectionHandle() {
        let selection = CGRect(x: 100, y: 80, width: 200, height: 160)
        let pin = QuickShotLayout.pinButton(beside: selection, on: area, area: area, avoiding: [])
        #expect(pin == CGRect(x: 312, y: 76, width: 32, height: 32))
    }

    @Test func fullDisplayPinIsEightPointsFromTheTopAndRightEdges() {
        let safeArea = area.insetBy(dx: 22, dy: 28)
        let controls = QuickShotLayout.place(dimensions: dimensions, toolbar: toolbar, selection: area, area: safeArea)
        let pin = QuickShotLayout.pinButton(beside: area, on: area, area: safeArea,
                                           avoiding: [controls.dimensions, controls.toolbar])
        #expect(pin == CGRect(x: 674, y: 32, width: 32, height: 32))
        #expect(!pin.intersects(controls.dimensions) && !pin.intersects(controls.toolbar))
    }

    @Test(arguments: [false, true])
    func toolbarFitsAtTheBottomOfTheOpenSide(_ openOnRight: Bool) {
        let selection = CGRect(x: openOnRight ? area.minX : area.maxX - 200, y: area.minY,
                               width: 200, height: area.height)
        let placement = QuickShotLayout.place(dimensions: dimensions, toolbar: toolbar,
                                              selection: selection, area: area)
        #expect(area.contains(placement.toolbar))
        let gap = openOnRight ? placement.toolbar.minX - selection.maxX : selection.minX - placement.toolbar.maxX
        #expect(gap == QuickShotLayout.selectionToolbarGap)
        #expect(placement.toolbar.maxY == area.maxY - QuickShotLayout.controlInset)
    }

    @Test func dimensionsMoveAboveTheToolbarWhenTheyOverlap() {
        let selection = CGRect(x: 270, y: 510, width: 200, height: 12)
        let placement = QuickShotLayout.place(dimensions: dimensions, toolbar: toolbar,
                                              selection: selection, area: area)
        #expect(placement.dimensions.maxY < placement.toolbar.minY)
        #expect(area.contains(placement.toolbar))
        #expect(area.contains(placement.dimensions))
    }

    @Test func bothControlsStayVisibleAndSeparateOnAVeryShortSelectionInACorner() {
        let selection = CGRect(x: 693, y: 0, width: 40, height: 23)
        let placement = QuickShotLayout.place(dimensions: dimensions, toolbar: toolbar,
                                              selection: selection, area: area)
        #expect(area.contains(placement.dimensions))
        #expect(area.contains(placement.toolbar))
        #expect(!placement.dimensions.intersects(placement.toolbar))
    }

    @Test func toolbarRemainsReachableWhenSelectionFillsTheDisplay() {
        let placement = QuickShotLayout.place(dimensions: dimensions, toolbar: toolbar,
                                              selection: area.insetBy(dx: -20, dy: -25), area: area)
        #expect(area.contains(placement.dimensions))
        #expect(area.contains(placement.toolbar))
        #expect(!placement.dimensions.intersects(placement.toolbar))
        #expect(placement.toolbar.midX == area.midX)
        #expect(placement.toolbar.maxY == area.maxY - QuickShotLayout.controlInset)
    }

    @Test func badgeStaysOffTheTopEdgeOfASelectionAtTheTopOfTheScreen() {
        let selection = CGRect(x: 55, y: 30, width: 260, height: 110)
        let placement = QuickShotLayout.place(dimensions: dimensions, toolbar: toolbar,
                                              selection: selection, area: area)
        #expect(!placement.dimensions.intersects(selection))
        #expect(!placement.dimensions.intersects(placement.toolbar))
        #expect(area.contains(placement.dimensions))
    }

    @Test func badgeClearsTheCornerHandlesWhenNothingOutsideHasRoom() {
        let selection = area.insetBy(dx: -20, dy: -25)
        let placement = QuickShotLayout.place(dimensions: dimensions, toolbar: toolbar,
                                              selection: selection, area: area)
        let topBand = CGRect(x: selection.minX, y: area.minY, width: selection.width,
                             height: ShotSelection.handleLength)
        #expect(!placement.dimensions.intersects(topBand))
    }

    @Test func narrowToolbarWrapsAllItemsInsideItsFrame() {
        let layout = QuickShotLayout.toolbar(dividers: [false, false, true, false, false, false], availableWidth: 98)
        #expect(layout.frames.count == 6)
        #expect(layout.size.width <= 98)
        #expect(Set(layout.frames.map(\.minY)).count > 1)
        let bounds = CGRect(origin: .zero, size: layout.size)
        #expect(layout.frames.allSatisfy { bounds.contains($0) })
    }

    @Test(arguments: [false, true])
    func stylePanelAndHelpStayVisibleAtEitherScreenEdge(_ trailing: Bool) {
        let bar = CGRect(x: trailing ? area.maxX - toolbar.width : area.minX,
                         y: area.minY + 70, width: toolbar.width, height: toolbar.height)
        let anchor = CGRect(x: trailing ? bar.maxX - 34 : bar.minX,
                            y: bar.minY, width: 34, height: bar.height)
        let placement = stylePanel(anchor: anchor, toolbar: bar)
        #expect(area.contains(placement.panel))
        #expect(area.contains(placement.help))
        #expect(placement.panel.minY > bar.maxY)
        #expect((placement.panel.minX...placement.panel.maxX).contains(anchor.midX))
    }

    @Test func stylePanelFlipsAboveTheToolbarNearTheBottom() {
        let bar = CGRect(x: area.minX + 100, y: area.maxY - toolbar.height - 8,
                         width: toolbar.width, height: toolbar.height)
        let anchor = CGRect(x: bar.midX - 17, y: bar.minY, width: 34, height: bar.height)
        let placement = stylePanel(anchor: anchor, toolbar: bar)
        #expect(placement.above)
        #expect(placement.panel.maxY < bar.minY)
        #expect(placement.help.maxY < placement.panel.minY)
    }

    @Test func stylePanelStaysOffTheSelectionWhenNeitherAboveNorBelowFits() {
        let selection = CGRect(x: area.minX + 40, y: area.minY + 200, width: 300, height: 200)
        let bar = CGRect(x: selection.minX, y: selection.maxY + 16, width: 300, height: toolbar.height)
        let anchor = CGRect(x: bar.minX, y: bar.minY, width: 34, height: bar.height)
        let placement = stylePanel(anchor: anchor, toolbar: bar, avoiding: [selection])
        #expect(!placement.panel.intersects(selection))
        #expect(area.contains(placement.panel))
        #expect(placement.beside)
        #expect(placement.panel.minX > bar.maxX)
    }

    @Test func stylePanelGoesAboveAToolbarThatSitsOverTheSelection() {
        let selection = CGRect(x: area.minX + 40, y: area.minY + 150, width: 300, height: 300)
        let bar = CGRect(x: selection.minX, y: selection.minY - 16 - toolbar.height,
                         width: toolbar.width, height: toolbar.height)
        let anchor = CGRect(x: bar.minX, y: bar.minY, width: 34, height: bar.height)
        let placement = stylePanel(anchor: anchor, toolbar: bar, avoiding: [selection])
        #expect(placement.above)
        #expect(!placement.panel.intersects(selection))
    }

    @Test func stylePanelPicksTheLeastCoveringSpotWhenNothingIsClear() {
        // A toolbar wider than the screen leaves no room beside it, nothing fits under it,
        // and the selection reaches to just over it: every spot on screen touches the selection.
        let bar = CGRect(x: area.minX, y: area.maxY - 60, width: area.width, height: toolbar.height)
        let selection = CGRect(x: area.minX, y: area.minY + 40, width: area.width, height: bar.minY - 20 - area.minY - 40)
        let anchor = CGRect(x: bar.minX, y: bar.minY, width: 34, height: bar.height)
        let placement = stylePanel(anchor: anchor, toolbar: bar, avoiding: [selection])
        #expect(area.contains(placement.panel))
        #expect(placement.above)
        #expect(selection.intersection(placement.panel).height < placement.panel.height)
    }

    @Test func textUsesTheSameStylePanelSizeAsRectangle() {
        #expect(QuickShotStyleControls.size(for: .text) == QuickShotStyleControls.size(for: .rectangle))
    }

    @Test func stylePanelFitsTheDesignWithAndWithoutThePalette() {
        let full = CGSize(width: 160, height: 46)
        #expect(QuickShotStyleControls.size(for: .rectangle) == full)
        #expect(QuickShotStyleControls.size(for: .stepNumber) == full)
        #expect(QuickShotStyleControls.size(for: .mosaic) == CGSize(width: 60, height: 46))
    }

    @Test func fixedLayoutLeavesRoomForTheStylePanelUnderTheImage() {
        let area = CGRect(x: 0, y: 0, width: 800, height: 900)
        let reserve = QuickShotStyleControls.size.height
        let layout = QuickShotLayout.fixed(image: CGSize(width: 400, height: 1200), toolbar: toolbar,
                                           reserve: reserve, area: area)
        let anchor = CGRect(x: layout.toolbar.minX, y: layout.toolbar.minY, width: 34, height: toolbar.height)
        let placement = stylePanel(anchor: anchor, toolbar: layout.toolbar, avoiding: [layout.image], in: area)
        #expect(!placement.panel.intersects(layout.image))
        #expect(placement.panel.minY > layout.toolbar.maxY)
        #expect(area.contains(placement.panel))
    }

    @Test func windowStylePanelAvoidsThePreviewWhenThereIsSpaceBelow() {
        let area = CGRect(x: 0, y: 0, width: 800, height: 900)
        let image = CGRect(x: 100, y: 80, width: 400, height: 320)
        let bar = QuickShotLayout.windowToolbar(toolbar, outside: image, in: area)
        let anchor = CGRect(x: bar.minX, y: bar.minY, width: 34, height: toolbar.height)
        let placement = stylePanel(anchor: anchor, toolbar: bar, avoiding: [image], in: area)
        #expect(!placement.panel.intersects(image))
        #expect(placement.panel.minY > bar.maxY)
        #expect(area.contains(placement.panel))
    }

    private func stylePanel(anchor: CGRect, toolbar: CGRect, avoiding obstacles: [CGRect] = [],
                            in area: CGRect? = nil) -> QuickShotLayout.StylePlacement {
        QuickShotLayout.stylePanel(size: QuickShotStyleControls.size,
                                  help: CGSize(width: QuickShotStyleControls.helpWidth,
                                               height: QuickShotStyleControls.helpHeight),
                                  anchor: anchor, toolbar: toolbar, avoiding: obstacles, area: area ?? self.area)
    }
}
