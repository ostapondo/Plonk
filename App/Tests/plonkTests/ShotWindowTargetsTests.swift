import AppKit
import Testing
@testable import plonk

struct ShotWindowTargetsTests {
    private let display = CGRect(x: 0, y: 0, width: 240, height: 180)
    private let frontBounds = CGRect(x: 30, y: 30, width: 90, height: 70)
    private let backBounds = CGRect(x: 70, y: 40, width: 100, height: 90)

    @Test func overlapHighlightsTheFrontWindow() {
        let point = CGPoint(x: 80, y: 50)
        let targets = stackedWindows()
        #expect(targets.target(at: point, from: display) == .window(1))
        #expect(targets.highlight(at: point, on: display) == frontBounds)
    }

    @Test func exposedAreaHighlightsTheBackWindow() {
        let point = CGPoint(x: 150, y: 70)
        let targets = stackedWindows()
        #expect(targets.target(at: point, from: display) == .window(2))
        #expect(targets.highlight(at: point, on: display) == backBounds)
    }

    @Test func unselectablePanelBlocksTheWindowBehindIt() {
        let point = CGPoint(x: 80, y: 50)
        let targets = stackedWindows(frontIsSelectable: false)
        #expect(targets.target(at: point, from: display) == .blocked)
        #expect(targets.highlight(at: point, on: display) == nil)
    }

    @Test func exposedDesktopClearsTheHighlight() {
        let point = CGPoint(x: 200, y: 150)
        let targets = stackedWindows()
        #expect(targets.target(at: point, from: display) == .desktop)
        #expect(targets.highlight(at: point, on: display) == nil)
    }

    @Test func closedWindowStopsBeingSelectableInTheFrozenSnapshot() {
        let point = CGPoint(x: 80, y: 50)
        var targets = stackedWindows()
        targets.exclude(1)
        #expect(targets.target(at: point, from: display) == .blocked)
        #expect(targets.highlight(at: point, on: display) == nil)
    }

    @Test func crossingDisplaysClipsTheHighlightAndKeepsTheWindowID() {
        let secondary = CGRect(x: -200, y: -50, width: 200, height: 150)
        let window = CGRect(x: -30, y: 20, width: 90, height: 70)
        let targets = ShotWindowTargets(frontToBack: [.init(id: 7, bounds: window, isSelectable: true)])
        let onSecondary = CGPoint(x: 180, y: 80)
        let onPrimary = CGPoint(x: 18, y: 32)

        #expect(targets.highlight(at: onSecondary, on: secondary) == CGRect(x: 170, y: 70, width: 30, height: 70))
        #expect(targets.highlight(at: onPrimary, on: display) == CGRect(x: 0, y: 20, width: 60, height: 70))
        #expect(targets.target(at: onSecondary, from: secondary) == .window(7))
        #expect(targets.target(at: onPrimary, from: display) == .window(7))
    }

    @Test func emptyPointOutsideTheOriginatingDisplayIsNotDesktop() {
        #expect(stackedWindows().target(at: CGPoint(x: -1, y: 90), from: display) == nil)
    }

    @Test func selectedWindowsAreOrderedBackToFrontForComposition() {
        let targets = stackedWindows()
        #expect(targets.selected([1, 2]).map(\.id) == [2, 1])
    }

    @Test(arguments: [CGSize(width: 39, height: 60), CGSize(width: 60, height: 39),
                      CGSize(width: 40, height: 60), CGSize(width: 60, height: 40)])
    func minimumSizeAndTopRowUseScreenPoints(_ size: CGSize) {
        let window = WindowServer.Window(id: 7, pid: 1, level: NSWindow.Level.normal.rawValue,
                                         bounds: CGRect(origin: .zero, size: size), onScreen: true, ownerName: "", title: "")
        let targets = ShotWindowTargets(windows: [window])
        let expected: ShotWindowTargets.Target = min(size.width, size.height) == 40 ? .window(7) : .blocked
        #expect(targets.target(at: CGPoint(x: 10, y: 0), from: display) == expected)
        #expect(targets.target(at: CGPoint(x: 10, y: -1), from: display) == nil)
    }

    @Test(arguments: [CGWindowLevelKey.mainMenuWindow, .dockWindow, .floatingWindow, .statusWindow])
    func systemSurfacesBlockTheDesktopAndWindows(_ key: CGWindowLevelKey) {
        let front = WindowServer.Window(id: 1, pid: 1, level: Int(CGWindowLevelForKey(key)), bounds: frontBounds,
                                        onScreen: true, ownerName: "", title: "")
        let back = WindowServer.Window(id: 2, pid: 1, level: 0, bounds: backBounds,
                                       onScreen: true, ownerName: "", title: "")
        let windows = [front, back].compactMap { WindowServer.screenshotWindow($0, displays: [(display, display)]) }
        let targets = ShotWindowTargets(windows: windows)
        for x in [40, 80] {
            let point = CGPoint(x: x, y: 50)
            #expect(targets.target(at: point, from: display) == .blocked)
            #expect(targets.highlight(at: point, on: display) == nil)
        }
    }

    @Test func fullDisplayDockSurfaceOnlyBlocksItsReservedEdge() {
        let dock = WindowServer.Window(id: 1, pid: 1, level: Int(CGWindowLevelForKey(.dockWindow)), bounds: display,
                                       onScreen: true, ownerName: "", title: "")
        let app = WindowServer.Window(id: 2, pid: 2, level: 0, bounds: backBounds,
                                      onScreen: true, ownerName: "", title: "")
        for (visible, edge) in [
            (CGRect(x: 0, y: 20, width: 240, height: 140), CGPoint(x: 100, y: 175)),
            (CGRect(x: 20, y: 20, width: 220, height: 160), CGPoint(x: 10, y: 100)),
            (CGRect(x: 0, y: 20, width: 220, height: 160), CGPoint(x: 230, y: 100))
        ] {
            let windows = [dock, app].compactMap { WindowServer.screenshotWindow($0, displays: [(display, visible)]) }
            let targets = ShotWindowTargets(windows: windows)
            let point = CGPoint(x: 100, y: 80)
            #expect(targets.target(at: point, from: display) == .window(2))
            #expect(targets.highlight(at: point, on: display) == backBounds)
            #expect(targets.target(at: edge, from: display) == .blocked)
            #expect(targets.target(at: CGPoint(x: 30, y: 80), from: display) == .desktop)
        }
        let hidden = CGRect(x: 0, y: 20, width: 240, height: 160)
        #expect(WindowServer.screenshotWindow(dock, displays: [(display, hidden)]) == nil)
    }

    @Test(arguments: [NSWindow.Level.floating.rawValue, NSWindow.Level.screenSaver.rawValue])
    func fullDisplayOverlaysDoNotBlockWindows(_ level: Int) {
        let overlay = WindowServer.Window(id: 1, pid: 1, level: level, bounds: display,
                                          onScreen: true, ownerName: "", title: "")
        let app = WindowServer.Window(id: 2, pid: 2, level: 0, bounds: backBounds,
                                      onScreen: true, ownerName: "", title: "")
        let windows = [overlay, app].compactMap { WindowServer.screenshotWindow($0, displays: [(display, display)]) }
        let targets = ShotWindowTargets(windows: windows)
        #expect(targets.target(at: CGPoint(x: 100, y: 80), from: display) == .window(2))
        #expect(targets.target(at: CGPoint(x: 30, y: 80), from: display) == .desktop)
    }

    @Test(arguments: [NSWindow.Level.normal.rawValue, NSWindow.Level.modalPanel.rawValue])
    func fullDisplayOrdinaryAndModalWindowsRemainTargets(_ level: Int) {
        let window = WindowServer.Window(id: 1, pid: 1, level: level, bounds: display,
                                         onScreen: true, ownerName: "", title: "")
        let windows = [window].compactMap { WindowServer.screenshotWindow($0, displays: [(display, display)]) }
        let targets = ShotWindowTargets(windows: windows)
        let expected: ShotWindowTargets.Target = level == NSWindow.Level.normal.rawValue ? .window(1) : .blocked
        #expect(targets.target(at: CGPoint(x: 100, y: 80), from: display) == expected)
    }

    private func stackedWindows(frontIsSelectable: Bool = true) -> ShotWindowTargets {
        ShotWindowTargets(frontToBack: [
            .init(id: 1, bounds: frontBounds, isSelectable: frontIsSelectable),
            .init(id: 2, bounds: backBounds, isSelectable: true),
        ])
    }
}
