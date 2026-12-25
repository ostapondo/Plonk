import AppKit
import Carbon.HIToolbox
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
        let scrollKey = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                                                      windowNumber: window.windowNumber, context: nil, characters: "s",
                                                      charactersIgnoringModifiers: "s", isARepeat: false,
                                                      keyCode: UInt16(kVK_ANSI_S)))
        #expect(window.makeFirstResponder(canvas))
        #expect(window.shortcut(for: scrollKey) == .scroll)
        #expect(canvas.selectDimension(at: dimensions.convert(CGPoint(x: 27, y: 14), to: nil)))
        #expect(window.firstResponder is NSTextView)
        #expect(window.shortcut(for: scrollKey) == nil)
    }

    @Test func secondaryToolbarOrdersActionsAndWaitsForAnImage() throws {
        _ = NSApplication.shared
        var action: QuickShotToolbar.Action?
        let toolbar = QuickShotToolbar(mode: .scrolling) { action = $0 }
        let buttons = toolbar.subviews.compactMap { $0 as? QuickShotButton }
        let titles: [LocalizedStringResource] = [
            .commonCancel, .shortcutCaptureText, .shotAfterEditor, .shotScrollTitle, .shotScrollSave, .shotEditorCopy,
        ]
        #expect(buttons.compactMap { $0.accessibilityLabel() } == titles.map { String(localized: $0) })
        #expect(buttons.map(\.isEnabled) == [true, false, false, false, false, false])
        let scroll = try #require(buttons.first { $0.isSelectedTool == true })
        #expect(scroll.accessibilityLabel() == String(localized: .shotScrollTitle))
        #expect(String(localized: scroll.tooltipTitle) == String(localized: .shotScrollStartAutomatic))
        #expect(toolbar.fittedSize(availableWidth: 600) == CGSize(width: 232, height: 44))
        #expect(ShotIcons.load("RecognizeText") != nil)
        for button in buttons { #expect(button.image?.size == CGSize(width: 24, height: 24)) }

        toolbar.setOutputEnabled(true)
        toolbar.setScrollToggle(enabled: true, mode: .manual)
        let enabled = buttons.allSatisfy { $0.isEnabled }
        #expect(enabled)
        let recognize = try #require(buttons.first { $0.accessibilityLabel() == String(localized: .shortcutCaptureText) })
        recognize.performClick(nil)
        #expect(action == .output(.recognize))
        buttons.first(where: { $0.accessibilityLabel() == String(localized: .shotEditorCopy) })?.performClick(nil)
        #expect(action == .output(.copy))
        toolbar.setScrollToggle(enabled: true, mode: .automatic)
        #expect(String(localized: scroll.tooltipTitle) == String(localized: .shotScrollResumeManual))
    }

    @Test func recognitionReceivesTheFullScrollingImageAfterClosingTheCapture() throws {
        let window = try makeWindow()
        let region = CGRect(x: 140, y: 160, width: 360, height: 200)
        window.canvas.select(region)
        let source = try #require(window.canvas.regionFrame)
        var closed = false
        var recognized: CGImage?
        let session = QuickShotSession(previousApp: nil, model: AppModel(), lastRegion: nil,
                                       rememberRegion: { _ in }, folder: { "" }, onClose: { closed = true },
                                       onEditor: { _, _ in }, onRecognize: { image in
            #expect(closed)
            recognized = image.cgImage(forProposedRect: nil, context: nil, hints: nil)
        }, onFinish: { _, _ in })
        session.windows = [window]
        let scroll = ScrollShotSession(frame: window.canvas.bounds, source: source, sourceOnDesktop: source,
                                       safeArea: window.safeArea, region: region, defaultMode: .manual)
        session.showScrolling(scroll, in: window)
        let image = try makeBitmap(width: 360, height: 2_400).image
        scroll.onFinish?(image, .recognize)
        #expect(recognized?.width == 360)
        #expect(recognized?.height == 2_400)
    }

    @Test func modeMenuTracksSelectionAndDisablesAutomaticDuringManualRecovery() throws {
        _ = NSApplication.shared
        let overlay = ScrollShotView(frame: CGRect(x: 0, y: 0, width: 700, height: 500),
                                     selection: CGRect(x: 60, y: 80, width: 400, height: 300),
                                     safeArea: CGRect(x: 0, y: 0, width: 700, height: 500))
        var progress = ScrollShotProgress()
        #expect(overlay.modeMenu() == nil)
        progress.receive(.accepted)
        overlay.update(progress)
        var menu = try #require(overlay.modeMenu())
        #expect(menu.items.map(\.title) == ShotScrollMode.allCases.map { String(localized: $0.title) })
        #expect(menu.items.map(\.state) == [.on, .off])
        #expect(menu.items.map(\.isEnabled) == [true, true])

        progress.select(.automatic)
        overlay.update(progress)
        menu = try #require(overlay.modeMenu())
        #expect(menu.items.map(\.state) == [.off, .on])
        progress.receive(.rejected, observation: .batch(points: 16))
        progress.select(.manual)
        overlay.update(progress)
        #expect(!overlay.subviews.contains { $0 is NSTextField })
        menu = try #require(overlay.modeMenu())
        #expect(menu.items.map(\.state) == [.on, .off])
        #expect(menu.items.map(\.isEnabled) == [true, false])
        progress.receive(.full)
        overlay.update(progress)
        #expect(overlay.modeMenu() == nil)
    }

    @Test(arguments: [true, false]) func cancelClosesTheWholeCapture(viaKeyboard: Bool) throws {
        let window = try makeWindow()
        var closes = 0
        let session = QuickShotSession(previousApp: nil, model: AppModel(), lastRegion: nil,
                                       rememberRegion: { _ in }, folder: { "" }, onClose: { closes += 1 },
                                       onEditor: { _, _ in }, onFinish: { _, _ in })
        session.windows = [window]
        let region = CGRect(x: 140, y: 160, width: 360, height: 200)
        window.canvas.select(region)
        let source = try #require(window.canvas.regionFrame)
        let scroll = ScrollShotSession(frame: window.canvas.bounds, source: source, sourceOnDesktop: source,
                                       safeArea: window.safeArea, region: region, defaultMode: .manual)
        session.showScrolling(scroll, in: window)
        let controls = try #require(scroll.view.toolbar.window as? ScrollShotControls)
        #expect(window.ignoresMouseEvents)
        #expect(!controls.ignoresMouseEvents)
        #expect(!controls.canBecomeKey)
        #expect(controls.level.rawValue > window.level.rawValue)

        if viaKeyboard {
            let escape = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                                                     timestamp: 0, windowNumber: window.windowNumber, context: nil,
                                                     characters: "\u{1B}", charactersIgnoringModifiers: "\u{1B}",
                                                     isARepeat: false, keyCode: UInt16(kVK_Escape)))
            #expect(session.handleShortcut(escape))
        } else {
            let cancel = try #require(scroll.view.toolbar.subviews.compactMap { $0 as? QuickShotButton }.first {
                $0.accessibilityLabel() == String(localized: .commonCancel)
            })
            cancel.performClick(nil)
        }

        #expect(closes == 1)
        #expect(session.scrolling == nil)
        #expect(session.windows.isEmpty)
    }

    @Test func swappingTheOverlayRestoresTheSameSelectionAndMarks() throws {
        let window = try makeWindow()
        let canvas = window.canvas
        let selection = CGRect(x: 140, y: 160, width: 360, height: 200)
        canvas.select(selection)
        let originalDimensions = try #require(canvas.subviews.compactMap { $0 as? QuickShotDimensions }.first)
        let lock = try #require(originalDimensions.subviews.compactMap { $0 as? QuickShotAspectLock }.first)
        #expect(lock.image?.size == CGSize(width: 12, height: 12))
        #expect(lock.image?.isTemplate == true)
        lock.performClick(nil)
        #expect(lock.isLocked)
        #expect(lock.image?.size == CGSize(width: 12, height: 12))
        #expect(lock.image?.isTemplate == true)
        canvas.annotation.tool = .pen
        let start = CGPoint(x: 0.2, y: 0.24)
        let end = CGPoint(x: 0.4, y: 0.32)
        #expect(canvas.annotation.beginMark(in: &canvas.marks.interaction, at: start, viewWidth: 600))
        canvas.marks.interaction.drag(to: end)
        canvas.marks.interaction.end(at: end)
        let old = try #require(canvas.selectedCrop)
        #expect(old.history.annotations.count == 1)
        let source = try #require(canvas.regionFrame)
        let overlay = ScrollShotView(frame: canvas.bounds, selection: source, safeArea: window.safeArea)

        window.showScrollOverlay(overlay)
        #expect(window.contentView === overlay)
        #expect(window.ignoresMouseEvents)
        let dimensions = try #require(overlay.subviews.compactMap { $0 as? QuickShotDimensions }.first)
        let fields = dimensions.subviews.compactMap { $0 as? QuickShotDimensionField }
        #expect(fields.map(\.stringValue) == ["180", "100"])
        #expect(fields.allSatisfy { !$0.isEditable && !$0.isSelectable && !$0.acceptsFirstResponder })
        #expect(!dimensions.subviews.contains { $0 is QuickShotAspectLock })
        let multiply = try #require(dimensions.subviews.compactMap { $0 as? NSImageView }.first)
        #expect(multiply.image?.size == CGSize(width: 12, height: 12))
        #expect(multiply.image?.isTemplate == true)
        overlay.updatePreview(try makeBitmap(width: 360, height: 2_400).image,
                              size: CGSize(width: 360, height: 2_400))
        #expect(fields.map(\.stringValue) == ["180", "100"])
        window.restoreCanvas()
        #expect(window.contentView === canvas)
        #expect(!window.ignoresMouseEvents)
        #expect(window.canvas.scrollSelection == selection)
        #expect(window.canvas.selectedCrop?.history.annotations == old.history.annotations)
        #expect(window.canvas.annotation.tool == .pen)
        #expect(lock.isLocked)
        let restoredFields = originalDimensions.subviews.compactMap { $0 as? QuickShotDimensionField }
        #expect(restoredFields.map(\.isEditable) == [true, true])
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
        #expect(annotation.beginMark(in: &canvas.marks.interaction, at: start, viewWidth: 180))
        canvas.marks.interaction.drag(to: end)
        canvas.marks.interaction.end(at: end)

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
        return QuickShotWindow(frame: frame, visibleFrame: frame, bitmap: bitmap, model: AppModel(),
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
