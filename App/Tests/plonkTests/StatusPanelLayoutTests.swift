import AppKit
import Testing

@testable import plonk

@Suite struct StatusPanelLayoutTests {
    private func content(sets: Int, workspaces: Int, zones: Int = 2) -> StatusPanelContent {
        var content = StatusPanelContent()
        content.zones = .init(
            front: .window(app: "Xcode"), zones: Array(repeating: ZoneRect(0, 0, 1, 1), count: zones), title: "",
            sets: (0..<sets).map { .init(name: "\($0)", title: "", zones: [], current: false) })
        content.workspaces = (0..<workspaces).map { .init(name: "\($0)", windows: 1) }
        content.tiles = StatusPanelContent.Tile.allCases
        return content
    }

    @Test func aPanelIsAsTallAsWhatIsOnIt() {
        let layout = StatusPanelLayout(content(sets: 6, workspaces: 3), available: 900)
        #expect(layout.setRows == 1)
        #expect(layout.workspaceRows == 3)
        #expect(layout.canvasHeight == 168)
        let parts: [CGFloat] = [24, 30, 168, 52, 1, 112, 60]
        #expect(layout.height == parts.reduce(0, +))
        var tilesOnly = StatusPanelContent()
        tilesOnly.tiles = [.ruler]
        #expect(StatusPanelLayout(tilesOnly, available: 900).height == 84)
    }

    @Test func longListsScrollAndShowThatTheyDo() {
        let layout = StatusPanelLayout(content(sets: 40, workspaces: 40), available: 900)
        #expect(layout.setRows == 2.5)
        #expect(layout.workspaceRows == 5.5)
    }

    @Test(arguments: [700, 560, 480, 400] as [CGFloat])
    func aCrowdedPanelStillFitsAShortScreen(available: CGFloat) {
        #expect(StatusPanelLayout(content(sets: 40, workspaces: 40), available: available).height <= available)
    }
}

@Suite struct StatusPanelPlacementTests {
    private let visible = CGRect(x: 0, y: 0, width: 1440, height: 875)
    private let size = CGSize(width: 320, height: 440)

    @Test func itHangsUnderTheIcon() {
        let icon = CGRect(x: 1000, y: 875, width: 30, height: 25)
        let frame = StatusPanelPlacement.frame(size: size, under: icon, visible: visible)
        #expect(frame.maxY == 875 - StatusPanelPlacement.gap)
        #expect(frame.maxX == icon.maxX + StatusPanelPlacement.overhang)
    }

    @Test func itStaysOnTheScreenAtEitherEnd() {
        let right = CGRect(x: 1410, y: 875, width: 30, height: 25)
        #expect(StatusPanelPlacement.frame(size: size, under: right, visible: visible).maxX == 1432)
        let left = CGRect(x: 10, y: 875, width: 30, height: 25)
        #expect(StatusPanelPlacement.frame(size: size, under: left, visible: visible).minX == 8)
        // A screen to the left of the first one has negative coordinates.
        let other = CGRect(x: -1440, y: 100, width: 1440, height: 800)
        let icon = CGRect(x: -20, y: 900, width: 30, height: 25)
        #expect(other.contains(StatusPanelPlacement.frame(size: size, under: icon, visible: other)))
    }

    private let screens = [
        CGRect(x: 0, y: 0, width: 1440, height: 900), CGRect(x: 1440, y: 0, width: 1920, height: 1080),
    ]

    @Test func theIconPressedDecidesTheScreen() {
        let button = CGRect(x: 1000, y: 875, width: 30, height: 25)
        let own = StatusPanelPlacement.icon(
            button: button, pointer: CGPoint(x: 1010, y: 890), screens: screens)
        #expect(own?.screen == 0)
        #expect(own?.frame == button)
        // The other menu bar's copy of the icon, pressed on its top row.
        let copy = StatusPanelPlacement.icon(
            button: button, pointer: CGPoint(x: 3000, y: 1080), screens: screens)
        #expect(copy?.screen == 1)
        #expect(copy?.frame == CGRect(x: 2985, y: 1055, width: 30, height: 25))
    }

    @Test func withoutAPointerTheButtonDecides() {
        let button = CGRect(x: 3000, y: 1055, width: 30, height: 25)
        #expect(StatusPanelPlacement.icon(button: button, pointer: nil, screens: screens)?.screen == 1)
        #expect(StatusPanelPlacement.icon(button: nil, pointer: nil, screens: screens)?.screen == 0)
        // Resting somewhere on the desk is not a press on the icon.
        let desk = CGPoint(x: 200, y: 400)
        #expect(StatusPanelPlacement.icon(button: button, pointer: desk, screens: screens)?.screen == 1)
        #expect(StatusPanelPlacement.icon(button: button, pointer: nil, screens: []) == nil)
    }

    @Test func aPressOnTheIconIsNotOutside() {
        let icon = CGRect(x: 1000, y: 876, width: 30, height: 22)
        #expect(StatusPanelPlacement.isOnIcon(CGPoint(x: 1010, y: 900), icon: icon))
        #expect(!StatusPanelPlacement.isOnIcon(CGPoint(x: 1010, y: 700), icon: icon))
        #expect(!StatusPanelPlacement.isOnIcon(CGPoint(x: 1040, y: 890), icon: icon))
        #expect(StatusPanelPlacement.isBesideIcon(CGPoint(x: icon.maxX + icon.width / 2 - 1, y: icon.midY), icon: icon))
        #expect(!StatusPanelPlacement.isBesideIcon(CGPoint(x: icon.maxX + icon.width, y: icon.midY), icon: icon))
    }
}
