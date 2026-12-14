import AppKit
import Testing
@testable import plonk

@MainActor
struct QuickShotWindowSnapTests {
    @Test func clickingAWindowRequestsCaptureWithItsID() throws {
        let (canvas, window) = try makeRegionCanvas()
        canvas.windowTarget = { _ in .window(37) }
        var windowID: CGWindowID?
        canvas.onWindowClick = { id, _, _ in windowID = id }
        let point = CGPoint(x: 100, y: 100)

        canvas.mouseDown(with: try mouse(.leftMouseDown, at: point, in: canvas, window: window))
        canvas.mouseUp(with: try mouse(.leftMouseUp, at: point, in: canvas, window: window))

        #expect(windowID == 37)
        #expect(!canvas.hasSelection)
    }

    @Test func shiftClickPassesTheMultiWindowModifier() throws {
        let (canvas, window) = try makeRegionCanvas()
        canvas.windowTarget = { _ in .window(37) }
        var addingWindow = false
        canvas.onWindowClick = { _, adding, _ in addingWindow = adding }
        let point = CGPoint(x: 100, y: 100)

        canvas.mouseDown(with: try mouse(.leftMouseDown, at: point, in: canvas, window: window, flags: .shift))
        canvas.mouseUp(with: try mouse(.leftMouseUp, at: point, in: canvas, window: window, flags: .shift))

        #expect(addingWindow)
    }

    @Test func draggingFromAWindowCreatesACropFromTheDisplayBitmap() throws {
        let (canvas, window) = try makeRegionCanvas()
        canvas.windowTarget = { _ in .window(37) }
        var output: ShotCrop?
        canvas.onOutput = { _, crop in output = crop }
        let start = CGPoint(x: 100, y: 100)
        let end = CGPoint(x: 115, y: 125)

        canvas.mouseDown(with: try mouse(.leftMouseDown, at: start, in: canvas, window: window))
        canvas.mouseDragged(with: try mouse(.leftMouseDragged, at: end, in: canvas, window: window))
        canvas.mouseUp(with: try mouse(.leftMouseUp, at: end, in: canvas, window: window))
        canvas.handle(.copy)

        #expect(ShotBitmap(capture: output?.image)?.size == CGSize(width: 30, height: 50))
    }

    @Test(arguments: [true, false])
    func mouseDownOwnsTheGestureEvenIfShiftChangesBeforeRelease(_ startWithShift: Bool) throws {
        let (canvas, window) = try makeRegionCanvas()
        canvas.windowTarget = { _ in .window(37) }
        var origin: Bool?
        var held: Bool?
        canvas.onWindowClick = { id, adding, shift in
            #expect(id == 37)
            origin = adding
            held = shift
        }
        let point = CGPoint(x: 100, y: 100)
        canvas.mouseDown(with: try mouse(.leftMouseDown, at: point, in: canvas, window: window,
                                         flags: startWithShift ? .shift : []))
        canvas.mouseUp(with: try mouse(.leftMouseUp, at: point, in: canvas, window: window,
                                       flags: startWithShift ? [] : .shift))
        #expect(origin == startWithShift)
        #expect(held == !startWithShift)
    }

    @Test func shiftDragIsIgnoredEvenAfterReturningToTheWindow() throws {
        let (canvas, window) = try makeRegionCanvas()
        canvas.windowTarget = { _ in .window(37) }
        var released = false
        canvas.onWindowClick = { id, adding, _ in
            #expect(id == nil && adding)
            released = true
        }
        let start = CGPoint(x: 100, y: 100)
        canvas.mouseDown(with: try mouse(.leftMouseDown, at: start, in: canvas, window: window, flags: .shift))
        canvas.mouseDragged(with: try mouse(.leftMouseDragged, at: CGPoint(x: 110, y: 110),
                                            in: canvas, window: window, flags: .shift))
        #expect(canvas.regionFrame == nil)
        canvas.mouseUp(with: try mouse(.leftMouseUp, at: start, in: canvas, window: window, flags: .shift))
        #expect(released && !canvas.hasSelection)
    }

    @Test(arguments: [
        CGRect(x: 100, y: 80, width: 500, height: 300),
        CGRect(x: 980, y: 80, width: 500, height: 300),
        CGRect(x: -38, y: -12, width: 1176, height: 734),
        CGRect(x: 20, y: 38, width: 1060, height: 614)
    ])
    func windowPreviewKeepsItsFrameEvenWhenTheToolbarMustOverlap(_ frame: CGRect) {
        let area = CGRect(x: 0, y: 20, width: 1100, height: 650)
        let toolbar = CGSize(width: 520, height: 42)
        let layout = QuickShotLayout.fixed(image: frame.size, toolbar: toolbar, area: area, preferred: frame)
        #expect(layout.image == frame)
        #expect(area.contains(layout.toolbar))
        if frame.height == 300 { #expect(!layout.image.intersects(layout.toolbar)) }
    }

    @Test func toolbarMovesAboveABottomAlignedWindowWithoutMovingTheImage() {
        let area = CGRect(x: 0, y: 20, width: 1100, height: 650)
        let frame = CGRect(x: 0, y: 160, width: 1100, height: 520)
        let layout = QuickShotLayout.fixed(image: frame.size, toolbar: CGSize(width: 520, height: 42),
                                           area: area, preferred: frame)
        #expect(layout.image == frame)
        #expect(area.contains(layout.toolbar))
        #expect(layout.toolbar.maxY < frame.minY)
    }

    @Test func selectionFeedbackPreservesTheFrozenPixelAndClearsDuringMultiSelect() throws {
        _ = NSApplication.shared
        let screen = try #require(NSScreen.screens.first)
        let session = QuickShotSession(previousApp: nil, model: AppModel(), lastRegion: nil,
                                       rememberRegion: { _ in }, folder: { "/tmp" }, onClose: {},
                                       onEditor: { _, _ in }, onFinish: { _, _ in })
        let context = try #require(ShotBitmap.whiteBackgroundContext(width: 500, height: 300))
        let bitmap = ShotBitmap(image: try #require(context.makeImage()), displaySize: screen.frame.size)
        let window = session.addWindow(for: screen, bitmap: bitmap, fixed: false)
        defer { window.canvas.handle(.cancel) }
        let display = CGSpace.flip(screen.frame)
        let local = CGRect(x: 40, y: 0, width: 180, height: 150)
        let bounds = local.offsetBy(dx: display.minX, dy: display.minY)
        let pointer = CGPoint(x: screen.frame.minX + 60, y: screen.frame.maxY)
        session.windowTargets = ShotWindowTargets(frontToBack: [.init(id: 7, bounds: bounds, isSelectable: true)])
        session.snapping = true
        session.configureTargets(in: window, on: screen)
        session.updateSelectionHints()
        session.updatePointer(at: pointer)
        let canvas = window.canvas
        #expect(canvas.windowOutlines.hover == local)
        #expect(canvas.controls.toolbar.isHidden)
        #expect(canvas.hint?.accessibilityLabel()?.contains(String(localized: .shotSelectMultipleWindowsHint)) == true)
        #expect(session.magnifier.hex == "#FFFFFF")

        session.shiftChanged(held: true)
        session.updatePointer(at: pointer)
        #expect(canvas.windowOutlines.extending)
        #expect(session.magnifier.hex == nil)
        canvas.onWindowClick?(7, true, true)
        #expect(canvas.windowOutlines.selected == [local])
        #expect(canvas.hint?.accessibilityLabel() == String(localized: .shotSelectedWindows(1)))
        canvas.onWindowClick?(nil, true, true)
        #expect(session.windowSelection.ids == [7])
        canvas.onWindowClick?(7, true, true)
        #expect(canvas.hint?.accessibilityLabel() == String(localized: .shotAddWindowHint))
        session.shiftChanged(held: false)
        session.updatePointer(at: pointer)
        #expect(session.magnifier.hex == "#FFFFFF")
        #expect(!canvas.windowOutlines.extending)
        canvas.handle(.selectDisplay)
        #expect(canvas.windowOutlines.hover == nil)
        #expect(session.magnifier.hex == nil)
        #expect(canvas.selection?.size == bitmap.size)
    }

    private func makeRegionCanvas() throws -> (QuickShotCanvas, NSWindow) {
        _ = NSApplication.shared
        let context = try #require(CGContext(
            data: nil, width: 1600, height: 1000, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let bitmap = ShotBitmap(image: try #require(context.makeImage()), displaySize: CGSize(width: 800, height: 500))
        let frame = CGRect(origin: .zero, size: bitmap.displaySize)
        let canvas = QuickShotCanvas(bitmap: bitmap, size: frame.size, safeArea: frame, fixed: false)
        let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = canvas
        return (canvas, window)
    }

    private func mouse(_ type: NSEvent.EventType, at point: CGPoint, in view: NSView, window: NSWindow,
                       flags: NSEvent.ModifierFlags = []) throws -> NSEvent {
        try #require(NSEvent.mouseEvent(with: type, location: view.convert(point, to: nil), modifierFlags: flags,
                                         timestamp: 0, windowNumber: window.windowNumber, context: nil,
                                         eventNumber: 0, clickCount: 1, pressure: 1))
    }
}
