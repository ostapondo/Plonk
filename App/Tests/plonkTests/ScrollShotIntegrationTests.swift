import AppKit
import Testing
@testable import plonk

@MainActor
struct ScrollShotIntegrationTests {
    @Test func scrollingEntryRequiresAnEligibleSelection() throws {
        let window = try makeWindow()
        let canvas = window.canvas
        var starts = 0
        canvas.onScroll = { starts += 1 }
        canvas.handle(.scroll)
        #expect(starts == 0)

        let pixels = CGRect(x: 140, y: 160, width: 360, height: 200)
        canvas.select(pixels)
        canvas.handle(.scroll)
        #expect(canvas.scrollSelection == pixels)
        #expect(canvas.regionFrame == CGRect(x: 70, y: 80, width: 180, height: 100))
        let dimensions = try #require(canvas.subviews.compactMap { $0 as? QuickShotDimensions }.first)
        #expect(starts == 1)
        #expect(window.makeFirstResponder(canvas))
        #expect(window.acceptsCanvasShortcuts)
        #expect(canvas.selectDimension(at: dimensions.convert(CGPoint(x: 27, y: 14), to: nil)))
        #expect(window.firstResponder is NSTextView)
        #expect(!window.acceptsCanvasShortcuts)
    }

    @Test func secondaryToolbarOrdersActionsAndWaitsForAnImage() {
        _ = NSApplication.shared
        var action: QuickShotToolbar.Action?
        let toolbar = QuickShotToolbar(mode: .scrolling) { action = $0 }
        let buttons = toolbar.subviews.compactMap { $0 as? QuickShotButton }
        let titles: [LocalizedStringResource] = [
            .commonCancel, .shotScrollPin, .shotText, .shotAfterEditor, .shotScroll, .shotEditorSaveToFolder,
            .shotEditorCopy,
        ]
        #expect(buttons.compactMap { $0.accessibilityLabel() } == titles.map { String(localized: $0) })
        #expect(buttons.map(\.isEnabled) == [true, false, false, false, true, false, false])
        #expect(buttons.first(where: { $0.isSelectedTool == true })?.accessibilityLabel() == String(localized: .shotScroll))
        for button in buttons { #expect(button.image != nil) }

        toolbar.setOutputEnabled(true)
        let enabled = buttons.allSatisfy { $0.isEnabled }
        #expect(enabled)
        buttons.first(where: { $0.accessibilityLabel() == String(localized: .shotEditorCopy) })?.performClick(nil)
        #expect(action == .output(.copy))
    }

    @Test func swappingTheOverlayRestoresTheSameSelectionAndMarks() throws {
        let window = try makeWindow()
        let canvas = window.canvas
        let selection = CGRect(x: 140, y: 160, width: 360, height: 200)
        canvas.select(selection)
        canvas.annotation.tool = .pen
        let start = CGPoint(x: 0.2, y: 0.24)
        let end = CGPoint(x: 0.4, y: 0.32)
        #expect(canvas.annotation.beginMark(in: &canvas.history, at: start, viewWidth: 600))
        canvas.history.drag(to: end)
        canvas.history.end(at: end)
        let old = try #require(canvas.selectedCrop)
        #expect(old.history.annotations.count == 1)
        let source = try #require(canvas.regionFrame)
        let overlay = ScrollShotView(frame: canvas.bounds, selection: source, safeArea: window.safeArea)

        window.showScrollOverlay(overlay)
        #expect(window.contentView === overlay)
        #expect(!overlay.subviews.contains { $0 is QuickShotDimensions })
        window.restoreCanvas()
        #expect(window.contentView === canvas)
        #expect(window.canvas.scrollSelection == selection)
        #expect(window.canvas.selectedCrop?.history.annotations == old.history.annotations)
        #expect(window.canvas.annotation.tool == .pen)
    }

    @Test func theMarkedResultUsesNativeLongImagePixelsAndFreshHistory() throws {
        let window = try makeWindow()
        let source = CGRect(x: 140, y: 160, width: 360, height: 200)
        let bitmap = try makeBitmap(width: 360, height: 2_400)
        let annotation = ShotAnnotationState(defaults: .init())
        window.showScrollResult(bitmap, region: source, model: AppModel(), annotation: annotation)
        let canvas = window.canvas

        #expect(window.scrollRegion == source)
        #expect(canvas.scrollSelection == nil)
        #expect(canvas.selectedCrop?.history.annotations.isEmpty == true)
        annotation.tool = .line
        let start = CGPoint(x: 0.2, y: 0.97)
        let end = CGPoint(x: 0.8, y: 0.97)
        #expect(annotation.beginMark(in: &canvas.history, at: start, viewWidth: 180))
        canvas.history.drag(to: end)
        canvas.history.end(at: end)

        let crop = try #require(canvas.selectedCrop)
        #expect(crop.scrollable)
        #expect(crop.history.annotations.map(\.kind) == [.line])
        #expect(crop.mosaicSource.viewport.size == bitmap.size)
        let rendered = try #require(crop.rendered())
        let png = try #require(ScreenshotManager.pngData(from: rendered))
        let rep = try #require(NSBitmapImageRep(data: png))
        #expect(rep.pixelsWide == 360)
        #expect(rep.pixelsHigh == 2_400)
    }

    private func makeWindow() throws -> QuickShotWindow {
        _ = NSApplication.shared
        let bitmap = try makeBitmap(width: 1_200, height: 800)
        let frame = CGRect(origin: .zero, size: bitmap.displaySize)
        return QuickShotWindow(frame: frame, visibleFrame: frame, bitmap: bitmap, fixed: false, model: AppModel(),
                               annotation: ShotAnnotationState(defaults: .init()), allowsScrolling: true)
    }

    private func makeBitmap(width: Int, height: Int) throws -> ShotBitmap {
        let context = try #require(ScrollShotImage.canvas(width: width, height: height))
        context.setFillColor(NSColor.white.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return ShotBitmap(image: try #require(context.makeImage()),
                          displaySize: CGSize(width: CGFloat(width) / 2, height: CGFloat(height) / 2))
    }
}
