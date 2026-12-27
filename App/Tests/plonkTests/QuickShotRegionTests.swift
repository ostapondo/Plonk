import AppKit
import SwiftUI
import Testing

@testable import plonk

@MainActor
struct QuickShotRegionTests {
    @Test(arguments: [false, true])
    func overlayCanReceiveKeysWithoutActivatingOrAnimating(_ fixed: Bool) throws {
        _ = NSApplication.shared
        let context = try #require(
            CGContext(
                data: nil, width: 320, height: 240, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let frame = CGRect(x: 0, y: 0, width: 320, height: 240)
        let bitmap = ShotBitmap(image: try #require(context.makeImage()), displaySize: frame.size)
        let model = AppModel()
        let window = QuickShotWindow(
            frame: frame, visibleFrame: frame, bitmap: bitmap,
            previewFrame: fixed ? frame : nil, model: model,
            annotation: ShotAnnotationState(defaults: model.config.shotAnnotationStyles))

        #expect(window.styleMask.contains(.nonactivatingPanel))
        #expect(window.animationBehavior == .none)
        #expect(window.canBecomeKey)
        #expect(!window.hidesOnDeactivate)
        #expect(window.initialFirstResponder === window.canvas)
    }

    @Test func regionFrameFollowsTheAreaBeingDrawn() throws {
        _ = NSApplication.shared
        let context = try #require(
            CGContext(
                data: nil, width: 800, height: 800, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(NSColor.white.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: 800, height: 800))
        let size = CGSize(width: 400, height: 400)
        let bitmap = ShotBitmap(image: try #require(context.makeImage()), displaySize: size)
        let frame = CGRect(origin: .zero, size: size)
        let canvas = QuickShotCanvas(bitmap: bitmap, size: size, safeArea: frame)
        let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = canvas
        let markup = try #require(canvas.subviews.compactMap { $0 as? QuickShotMarkupView }.first)

        func event(_ type: NSEvent.EventType, _ x: CGFloat, _ y: CGFloat) throws -> NSEvent {
            try mouse(type, at: CGPoint(x: x, y: y), in: canvas, window: window)
        }

        #expect(canvas.regionFrame == nil && !canvas.isDraggingRegionBoundary)
        let shade = try previewPixel(markup, x: 170, y: 170)
        #expect(shade.redComponent < 0.8)
        canvas.mouseDown(with: try event(.leftMouseDown, 100, 100))
        #expect(canvas.isDraggingRegionBoundary && canvas.regionFrame == nil)
        canvas.mouseDragged(with: try event(.leftMouseDragged, 160, 100))
        #expect(canvas.regionFrame == nil)

        canvas.mouseDragged(with: try event(.leftMouseDragged, 240, 240))
        #expect(canvas.regionFrame != nil)
        #expect(try previewPixel(markup, x: 170, y: 170).redComponent > 0.98)
        #expect(try previewPixel(markup, x: 50, y: 50) == shade)
        canvas.mouseDragged(with: try event(.leftMouseDragged, 100, 100))
        #expect(canvas.regionFrame == nil)
        #expect(try previewPixel(markup, x: 170, y: 170) == shade)
        canvas.mouseUp(with: try event(.leftMouseUp, 240, 240))
        #expect(canvas.regionFrame != nil && !canvas.isDraggingRegionBoundary)

        canvas.mouseDown(with: try event(.leftMouseDown, 240, 170))
        #expect(canvas.isDraggingRegionBoundary)
        canvas.mouseUp(with: try event(.leftMouseUp, 260, 170))
        #expect(canvas.regionFrame?.maxX == 260 && !canvas.isDraggingRegionBoundary)

        let rectangle = try #require(canvas.controls.toolbar.subviews.compactMap { $0 as? QuickShotButton }.first)
        #expect(rectangle.accessibilityLabel() == String(localized: .toolRectangle))
        rectangle.performClick(nil)
        #expect(canvas.annotation.tool == .rectangle)
        rectangle.performClick(nil)
        #expect(canvas.annotation.tool == nil)
        canvas.mouseDown(with: try event(.leftMouseDown, 160, 170))
        canvas.mouseUp(with: try event(.leftMouseUp, 180, 170))
        #expect(canvas.regionFrame?.minX == 120 && canvas.regionFrame?.maxX == 280)

        canvas.clearSelection()
        #expect(canvas.regionFrame == nil)
        canvas.select()
        #expect(canvas.regionFrame == frame)
    }

    @Test func aRestoredRegionIsCutFromTheCurrentBitmap() throws {
        _ = NSApplication.shared
        let context = try #require(
            CGContext(
                data: nil, width: 1600, height: 1000, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 1600, height: 1000))
        let bitmap = ShotBitmap(image: try #require(context.makeImage()), displaySize: CGSize(width: 800, height: 500))
        let frame = CGRect(origin: .zero, size: bitmap.displaySize)
        let canvas = QuickShotCanvas(bitmap: bitmap, size: frame.size, safeArea: frame)
        let rect = CGRect(x: 140, y: 200, width: 360, height: 280)

        canvas.select(rect)
        let markup = try #require(canvas.subviews.compactMap { $0 as? QuickShotMarkupView }.first)
        let toolbar = try #require(canvas.subviews.compactMap { $0 as? QuickShotToolbar }.first)
        #expect(canvas.regionFrame == CGRect(x: 70, y: 100, width: 180, height: 140))
        let corner = try previewPixel(markup, x: 70, y: 101)
        #expect(corner.blueComponent > 0.8 && corner.redComponent < 0.2)
        #expect(!toolbar.isHidden && !canvas.isWaitingForSelection)

        var output: ShotCrop?
        canvas.onOutput = { _, crop in output = crop }
        canvas.handle(.save)
        let crop = try #require(output)
        #expect(crop.rect == rect)
        let pixels = try #require(crop.image.representations.first as? NSBitmapImageRep)
        #expect(pixels.colorAt(x: 0, y: 0)?.redComponent == 1)
    }

    @Test(arguments: [ShotPinMode.still, .live])
    func pinButtonAppearsBesideTheSelectionAndDeliversItsCrop(_ mode: ShotPinMode) throws {
        _ = NSApplication.shared
        let frame = CGRect(x: 0, y: 0, width: 800, height: 500)
        let context = try #require(
            CGContext(
                data: nil, width: 800, height: 500, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let bitmap = ShotBitmap(image: try #require(context.makeImage()), displaySize: frame.size)
        let canvas = QuickShotCanvas(bitmap: bitmap, size: frame.size, safeArea: frame, pinMode: mode)
        let pin = try #require(canvas.subviews.compactMap { $0 as? QuickShotButton }.first)
        let toolbar = try #require(canvas.subviews.compactMap { $0 as? QuickShotToolbar }.first)
        let selection = CGRect(x: 100, y: 80, width: 200, height: 160)

        #expect(pin.isHidden)
        canvas.select(selection)
        #expect(!pin.isHidden)
        #expect(pin.accessibilityLabel() == String(localized: mode.actionTitle))
        #expect(pin.frame == CGRect(x: 312, y: 76, width: 32, height: 32))
        #expect(pin.image?.size == CGSize(width: 24, height: 24))
        #expect(pin.image?.isTemplate == true)
        #expect(
            !toolbar.subviews.compactMap { $0 as? QuickShotButton }.contains {
                $0.accessibilityLabel() == pin.accessibilityLabel()
            })

        var crop: ShotCrop?
        canvas.onOutput = { action, value in
            if action == .pin { crop = value }
        }
        pin.performClick(nil)
        #expect(crop?.rect == selection)
        canvas.clearSelection()
        #expect(pin.isHidden)
    }

    @Test func addingATipGrowsTheHintUpwards() {
        let tips = QuickShotTips([.shotSelectDisplayHint, .shotCopyColorHint])
        tips.setFrameOrigin(CGPoint(x: 12, y: 400))
        let bottom = tips.frame.maxY
        tips.setTips([.shotSelectDisplayHint, .shotRestoreRegionHint, .shotCopyColorHint])
        #expect(tips.frame.maxY == bottom)
        #expect(tips.frame.minX == 12)
        #expect(tips.accessibilityLabel()?.contains(String(localized: .shotRestoreRegionHint)) == true)
        #expect(tips.hitTest(.zero) == nil)
    }

    @Test func exactDimensionsAreUsedByTheSavedRetinaCrop() throws {
        _ = NSApplication.shared
        let context = try #require(
            CGContext(
                data: nil, width: 1600, height: 1000, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let bitmap = ShotBitmap(image: try #require(context.makeImage()), displaySize: CGSize(width: 800, height: 500))
        let frame = CGRect(origin: .zero, size: bitmap.displaySize)
        let canvas = QuickShotCanvas(bitmap: bitmap, size: frame.size, safeArea: frame)
        let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = canvas
        let start = try mouse(.leftMouseDown, at: CGPoint(x: 100, y: 100), in: canvas, window: window)
        let end = try mouse(.leftMouseUp, at: CGPoint(x: 280, y: 260), in: canvas, window: window)
        canvas.mouseDown(with: start)
        canvas.mouseUp(with: end)
        let controls = try #require(canvas.subviews.compactMap { $0 as? QuickShotDimensions }.first)
        #expect(canvas.selectDimension(at: controls.convert(CGPoint(x: 27, y: 14), to: nil)))
        try input("800", command: #selector(NSResponder.insertTab(_:)), in: window)
        try input("600", command: #selector(NSResponder.insertNewline(_:)), in: window)

        var output: ShotCrop?
        canvas.onOutput = { _, crop in output = crop }
        canvas.handle(.save)
        let rendered = try #require(output?.rendered())
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).png")
        defer { try? FileManager.default.removeItem(at: file) }
        let path = try #require(ScreenshotManager.save(rendered, to: .path(file.path)))
        let png = try #require(NSBitmapImageRep(data: Data(contentsOf: URL(fileURLWithPath: path))))
        #expect(png.pixelsWide == 800)
        #expect(png.pixelsHigh == 600)
    }

    @Test func openingTheEditorPassesTheLineCropAndItsRedoHistory() throws {
        _ = NSApplication.shared
        let frame = CGRect(x: 0, y: 0, width: 800, height: 500)
        let context = try #require(
            CGContext(
                data: nil, width: 800, height: 500, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(NSColor.white.cgColor)
        context.fill(frame)
        let bitmap = ShotBitmap(image: try #require(context.makeImage()), displaySize: frame.size)
        let annotation = ShotAnnotationState(defaults: .init(line: .init(width: 8, color: .red)))
        let canvas = QuickShotCanvas(
            bitmap: bitmap, size: frame.size, safeArea: frame,
            annotation: annotation)
        let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = canvas

        func gesture(from start: CGPoint, to end: CGPoint) throws {
            canvas.mouseDown(with: try mouse(.leftMouseDown, at: start, in: canvas, window: window))
            canvas.mouseDragged(with: try mouse(.leftMouseDragged, at: end, in: canvas, window: window))
            canvas.mouseUp(with: try mouse(.leftMouseUp, at: end, in: canvas, window: window))
        }

        try gesture(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 380, y: 300))
        let toolbar = try #require(canvas.subviews.compactMap { $0 as? QuickShotToolbar }.first)
        let buttons = toolbar.subviews.compactMap { $0 as? QuickShotButton }
        let lineTitle = String(localized: Annotation.Kind.line.title)
        let lineIndex = try #require(buttons.firstIndex { $0.accessibilityLabel() == lineTitle })
        let arrowIndex = try #require(buttons.firstIndex { $0.accessibilityLabel() == String(localized: .toolArrow) })
        #expect(lineIndex + 1 == arrowIndex)
        #expect(String(localized: buttons[lineIndex].tooltipTitle) == lineTitle)
        #expect(buttons[lineIndex].image != nil)
        buttons[lineIndex].performClick(nil)
        #expect(buttons[lineIndex].isSelectedTool == true)

        try gesture(from: CGPoint(x: 150, y: 150), to: CGPoint(x: 430, y: 150))
        annotation.styles.line = .init(width: 12, color: .blue)
        try gesture(from: CGPoint(x: 170, y: 220), to: CGPoint(x: 320, y: 220))
        canvas.handle(.undo)

        var output: ShotCrop?
        canvas.onOutput = { action, crop in
            if case .editor = action { output = crop }
        }
        let editor = try #require(buttons.first { $0.accessibilityLabel() == String(localized: .shotAfterEditor) })
        editor.performClick(nil)

        let crop = try #require(output)
        #expect(crop.history.annotations.map(\.kind) == [.line])
        #expect(crop.history.canRedo)
        let rendered = try #require(crop.rendered())
        let png = try #require(ScreenshotManager.pngData(from: rendered))
        let rep = try #require(NSBitmapImageRep(data: png))
        #expect(rep.pixelsWide == 280 && rep.pixelsHigh == 200)
        for x in [47, 279] {
            let pixel = try #require(rep.colorAt(x: x, y: 50)?.usingColorSpace(.sRGB))
            #expect(pixel.redComponent > 0.8 && pixel.greenComponent < 0.4)
        }
        let outsideCap = try #require(rep.colorAt(x: 46, y: 46)?.usingColorSpace(.sRGB))
        #expect(outsideCap.greenComponent > 0.95)

        var history = crop.history
        history.redo()
        let restored = try #require(history.annotations.last)
        #expect(restored.kind == .line)
        #expect(restored.colorIndex == AnnotationColor.blue.index)
        #expect(abs(restored.width * crop.image.size.width - 12) < 0.0001)
        let editorImage = try #require(crop.image.annotated(with: history.annotations))
        let editorPNG = try #require(ScreenshotManager.pngData(from: editorImage))
        let editorRep = try #require(NSBitmapImageRep(data: editorPNG))
        let pixel = try #require(editorRep.colorAt(x: 100, y: 120)?.usingColorSpace(.sRGB))
        #expect(pixel.blueComponent > 0.8 && pixel.redComponent < 0.4)
    }

    private func previewPixel(_ markup: QuickShotMarkupView, x: Int, y: Int) throws -> NSColor {
        let size = markup.bounds.size
        let renderer = ImageRenderer(content: markup.rootView.frame(width: size.width, height: size.height))
        let image = try #require(renderer.cgImage)
        return try #require(NSBitmapImageRep(cgImage: image).colorAt(x: x, y: y)?.usingColorSpace(.sRGB))
    }

    private func mouse(_ type: NSEvent.EventType, at point: CGPoint, in view: NSView, window: NSWindow) throws
        -> NSEvent
    {
        try #require(
            NSEvent.mouseEvent(
                with: type, location: view.convert(point, to: nil), modifierFlags: [],
                timestamp: 0, windowNumber: window.windowNumber, context: nil,
                eventNumber: 0, clickCount: 1, pressure: 1))
    }

    private func input(_ text: String, command: Selector, in window: NSWindow) throws {
        let editor = try #require(window.firstResponder as? NSTextView)
        editor.insertText(text, replacementRange: editor.selectedRange())
        editor.doCommand(by: command)
    }
}
