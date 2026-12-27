import AppKit
import Testing

@testable import plonk

@MainActor
struct QuickShotFixedTests {
    @Test func scaledImageAndToolbarBothFitInTheVisibleArea() {
        let area = CGRect(x: 0, y: 24, width: 400, height: 276)
        let original = CGSize(width: 602, height: 402)
        let layout = QuickShotLayout.fixed(
            image: original, toolbar: CGSize(width: 260, height: 42),
            reserve: QuickShotStyleControls.size.height, area: area)

        #expect(area.contains(layout.image))
        #expect(area.contains(layout.toolbar))
        #expect(!layout.image.intersects(layout.toolbar))
        #expect(layout.image.width < original.width)
        #expect(abs(layout.image.width / layout.image.height - original.width / original.height) < 0.0001)
    }

    @Test func partlyOffscreenWindowKeepsItsOriginalPositionAndSize() throws {
        let canvas = try makeCanvas(partlyOffscreen: true)
        #expect(canvas.markup.frame == CGRect(x: 130, y: -20, width: 602, height: 402))
        #expect(canvas.bounds.contains(canvas.controls.toolbar.frame))
    }

    @Test func fixedCanvasHidesTheCropControls() throws {
        let canvas = try makeCanvas()
        let controls = try #require(canvas.subviews.compactMap { $0 as? QuickShotDimensions }.first)
        let toolbar = try #require(canvas.subviews.compactMap { $0 as? QuickShotToolbar }.first)

        #expect(controls.isHidden)
        #expect(!toolbar.isHidden)
        let first = try #require(toolbar.subviews.compactMap { $0 as? QuickShotButton }.first)
        #expect(first.accessibilityLabel() == String(localized: .toolRectangle))
    }

    @Test func markedOutputKeepsAllPixelsWhenThePreviewExtendsPastTheDisplay() throws {
        let canvas = try makeCanvas(partlyOffscreen: true)
        let toolbar = try #require(canvas.subviews.compactMap { $0 as? QuickShotToolbar }.first)
        let pen = try #require(
            toolbar.subviews.compactMap { $0 as? QuickShotButton }.first {
                $0.accessibilityLabel() == String(localized: Annotation.Kind.pen.title)
            })
        let markup = try #require(canvas.subviews.compactMap { $0 as? QuickShotMarkupView }.first)
        pen.performClick(nil)
        try drawMark(in: canvas, imageFrame: markup.frame)
        var output: ShotCrop?
        canvas.onOutput = { _, crop in output = crop }

        canvas.handle(.save)

        let crop = try #require(output)
        #expect(crop.history.annotations.count == 1)
        let rendered = try #require(crop.rendered())
        let data = try #require(ScreenshotManager.pngData(from: rendered))
        let png = try #require(NSBitmapImageRep(data: data))
        #expect(png.pixelsWide == 1204)
        #expect(png.pixelsHigh == 804)
    }

    @Test func outputCommitsTheActiveTextDraftBeforeCreatingTheCrop() throws {
        let annotation = ShotAnnotationState(defaults: .init())
        annotation.tool = .text
        let canvas = try makeCanvas(annotation: annotation)
        let window = NSWindow(contentRect: canvas.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = canvas
        let image = canvas.markup.frame
        let point = CGPoint(x: image.midX, y: image.midY)
        canvas.mouseDown(with: try mouse(.leftMouseDown, at: point, in: canvas, window: window))
        let editor = try #require(canvas.marks.input.subviews.first as? NSTextView)
        editor.insertText("Draft\ncontent", replacementRange: NSRange(location: NSNotFound, length: 0))
        let originalFrame = editor.frame
        let layout = try #require(editor.layoutManager)
        let glyph = layout.glyphIndexForCharacter(at: 7)
        let line = layout.lineFragmentUsedRect(forGlyphAt: glyph, effectiveRange: nil)
        let insertionPoint = canvas.convert(
            CGPoint(x: layout.location(forGlyphAt: glyph).x, y: line.midY), from: editor)
        #expect(canvas.marks.history.annotations.isEmpty)
        var output: ShotCrop?
        canvas.onOutput = { _, crop in output = crop }

        canvas.handle(.save)

        let mark = try #require(output?.history.annotations.first)
        #expect(canvas.marks.draft == nil)
        #expect(mark.text?.content == "Draft\ncontent")
        #expect(mark.points == [CGPoint(x: 0.5, y: 0.5)])
        #expect(mark.text?.pointFraction == 1.0 / 602)
        #expect(canvas.marks.selectedText == mark.id)
        let savedBounds = mark.textBounds(in: CGRect(origin: .zero, size: image.size))
        #expect(abs(savedBounds.minX - originalFrame.minX) < 0.01)
        #expect(abs(savedBounds.minY - originalFrame.minY) < 0.01)
        #expect(abs(savedBounds.width - originalFrame.width) < 0.01)
        #expect(abs(savedBounds.height - originalFrame.height) < 0.01)

        annotation.tool = .arrow
        canvas.mouseDown(with: try mouse(.leftMouseDown, at: insertionPoint, in: canvas, window: window))
        canvas.mouseUp(with: try mouse(.leftMouseUp, at: insertionPoint, in: canvas, window: window))
        #expect(annotation.tool == .text)
        #expect(canvas.marks.selectedText == mark.id)
        #expect(canvas.marks.draft == nil)
        #expect(canvas.marks.history.annotations.count == 1)

        canvas.mouseDown(with: try mouse(.leftMouseDown, at: insertionPoint, in: canvas, window: window, clicks: 2))
        canvas.mouseUp(with: try mouse(.leftMouseUp, at: insertionPoint, in: canvas, window: window, clicks: 2))
        let reopened = try #require(canvas.marks.input.subviews.first as? NSTextView)
        #expect(reopened.string == "Draft\ncontent")
        #expect(reopened.frame == originalFrame)
        #expect(reopened.selectedRange() == NSRange(location: 7, length: 0))
        #expect(canvas.marks.preview.resolved().isEmpty)
        canvas.marks.finishText()
        canvas.marks.stepHistory(redo: false)
        #expect(canvas.marks.history.annotations.isEmpty)
    }

    @Test func canvasDrawsWithTheCaptureStyle() throws {
        let annotation = ShotAnnotationState(defaults: .init())
        annotation.styles.rectangle = .init(width: 5, color: .green)
        let canvas = try makeCanvas(annotation: annotation)
        let toolbar = try #require(canvas.subviews.compactMap { $0 as? QuickShotToolbar }.first)
        let rectangle = try #require(
            toolbar.subviews.compactMap { $0 as? QuickShotButton }.first {
                $0.accessibilityLabel() == String(localized: Annotation.Kind.rectangle.title)
            })
        let markup = try #require(canvas.subviews.compactMap { $0 as? QuickShotMarkupView }.first)
        rectangle.performClick(nil)
        try drawMark(in: canvas, imageFrame: markup.frame)
        var output: ShotCrop?
        canvas.onOutput = { _, crop in output = crop }

        canvas.handle(.save)

        let mark = try #require(output?.history.annotations.first)
        #expect(mark.kind == .rectangle)
        #expect(mark.colorIndex == AnnotationColor.green.index)
        #expect(abs(mark.width * markup.frame.width - 5) < 0.0001)
    }

    @Test func highlightControlsRestyleTheCurrentMarkAndKeepTheStyleThroughEditorHandoff() throws {
        let annotation = ShotAnnotationState(defaults: .init())
        let canvas = try makeCanvas(annotation: annotation)
        let toolbar = try #require(canvas.subviews.compactMap { $0 as? QuickShotToolbar }.first)
        let markup = try #require(canvas.subviews.compactMap { $0 as? QuickShotMarkupView }.first)
        let buttons = toolbar.subviews.compactMap { $0 as? QuickShotButton }
        let mosaic = try #require(buttons.firstIndex { $0.accessibilityLabel() == String(localized: .toolMosaic) })
        let highlight = try #require(
            buttons.firstIndex {
                $0.accessibilityLabel() == String(localized: .toolRegionHighlight)
            })
        let rectangle = try #require(buttons.first { $0.accessibilityLabel() == String(localized: .toolRectangle) })
        #expect(highlight == mosaic + 1)
        buttons[highlight].performClick(nil)
        try drawMark(in: canvas, imageFrame: markup.frame)
        let style = try #require(
            canvas.marks.strokeStyle(.regionHighlight, in: annotation, viewWidth: markup.frame.width))
        style.wrappedValue = .init(width: 4, color: .blue)
        try drawMark(in: canvas, imageFrame: markup.frame.offsetBy(dx: 0, dy: -35))
        style.wrappedValue = .init(width: 8, color: .green)
        rectangle.performClick(nil)
        buttons[highlight].performClick(nil)
        style.wrappedValue = .init(width: 6, color: .purple)

        var output: ShotCrop?
        canvas.onOutput = { action, crop in
            if case .editor = action { output = crop }
        }
        let editor = try #require(buttons.first { $0.accessibilityLabel() == String(localized: .shotAfterEditor) })
        editor.performClick(nil)
        let crop = try #require(output)
        #expect(crop.history.annotations.map { $0.width * crop.rect.width } == [4, 8])
        #expect(
            crop.history.annotations.map(\.colorIndex) == [AnnotationColor.blue.index, AnnotationColor.green.index])
        annotation.enterEditor()
        var interaction = AnnotationInteraction(history: crop.history)
        annotation.beginMark(in: &interaction, at: .zero, viewWidth: 300, pixelWidth: crop.rect.width)
        let next = try #require(interaction.live)
        #expect(next.width * crop.rect.width == 6)
        #expect(next.colorIndex == AnnotationColor.purple.index)
        #expect(ShotAnnotationState(defaults: .init()).styles.regionHighlight == .init(width: 0, color: .red))
    }

    @Test(arguments: [Annotation.Kind.ellipse, .line], [false, true])
    func shiftUpdatesTheLiveMarkWithoutMovingThePointer(kind: Annotation.Kind, shiftAtRelease: Bool) throws {
        let annotation = ShotAnnotationState(defaults: .init())
        annotation.tool = kind
        let canvas = try makeCanvas(annotation: annotation)
        let window = NSWindow(contentRect: canvas.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = canvas
        let markup = try #require(canvas.subviews.compactMap { $0 as? QuickShotMarkupView }.first)
        let start = CGPoint(x: markup.frame.minX + 20, y: markup.frame.minY + 20)
        let end = CGPoint(x: start.x + 60, y: start.y + 20)
        canvas.mouseDown(with: try mouse(.leftMouseDown, at: start, in: canvas, window: window))
        canvas.mouseDragged(with: try mouse(.leftMouseDragged, at: end, in: canvas, window: window))
        let free = try #require(markup.rootView.preview.live)
        #expect(abs(free.boundingRect(in: markup.frame.size).height - 20) < 0.0001)

        canvas.flagsChanged(with: try shiftEvent(down: true))
        let constrained = try #require(markup.rootView.preview.live)
        let expectedHeight = kind == .line ? hypot(60.0, 20.0) * sin(Double.pi / 12) : 60
        #expect(abs(constrained.boundingRect(in: markup.frame.size).height - expectedHeight) < 0.0001)
        if !shiftAtRelease { canvas.flagsChanged(with: try shiftEvent(down: false)) }
        let preview = try #require(markup.rootView.preview.live)
        #expect(preview == (shiftAtRelease ? constrained : free))

        canvas.mouseUp(
            with: try mouse(
                .leftMouseUp, at: end, in: canvas, window: window,
                flags: shiftAtRelease ? .shift : []))
        canvas.flagsChanged(with: try shiftEvent(down: false))
        #expect(markup.rootView.preview.live == nil)
        #expect(markup.rootView.preview.annotations == [preview])
    }

    private func makeCanvas(annotation: ShotAnnotationState? = nil, partlyOffscreen: Bool = false) throws
        -> QuickShotCanvas
    {
        _ = NSApplication.shared
        let context = try #require(
            CGContext(
                data: nil, width: 1204, height: 804, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let bitmap = ShotBitmap(image: try #require(context.makeImage()), displaySize: CGSize(width: 602, height: 402))
        let frame = CGRect(x: 0, y: 0, width: 900, height: 700)
        let origin = partlyOffscreen ? CGPoint(x: 130, y: -20) : CGPoint(x: 130, y: 80)
        let preview = CGRect(origin: origin, size: bitmap.displaySize)
        return QuickShotCanvas(
            bitmap: bitmap, size: frame.size, safeArea: frame, previewFrame: preview,
            annotation: annotation)
    }

    private func drawMark(in canvas: QuickShotCanvas, imageFrame: CGRect) throws {
        let window = NSWindow(contentRect: canvas.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = canvas
        let points: [(NSEvent.EventType, CGPoint)] = [
            (.leftMouseDown, CGPoint(x: imageFrame.minX + 20, y: imageFrame.midY)),
            (.leftMouseUp, CGPoint(x: imageFrame.maxX - 20, y: imageFrame.midY + 20)),
        ]
        for (type, point) in points {
            let event = try mouse(type, at: point, in: canvas, window: window)
            if type == .leftMouseDown {
                canvas.mouseDown(with: event)
            } else {
                canvas.mouseUp(with: event)
            }
        }
    }

    private func mouse(
        _ type: NSEvent.EventType, at point: CGPoint, in canvas: QuickShotCanvas, window: NSWindow,
        flags: NSEvent.ModifierFlags = [], clicks: Int = 1
    ) throws -> NSEvent {
        try #require(
            NSEvent.mouseEvent(
                with: type, location: canvas.convert(point, to: nil), modifierFlags: flags,
                timestamp: 0, windowNumber: window.windowNumber, context: nil,
                eventNumber: 0, clickCount: clicks, pressure: 1))
    }

    private func shiftEvent(down: Bool) throws -> NSEvent {
        let event = try #require(CGEvent(keyboardEventSource: nil, virtualKey: 56, keyDown: down))
        event.type = .flagsChanged
        event.flags = down ? .maskShift : []
        return try #require(NSEvent(cgEvent: event))
    }
}
