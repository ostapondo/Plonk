import AppKit
import Testing
@testable import plonk

struct ShotAfterCaptureTests {
    @Test func oldConfigDefaultsToQuickActions() throws {
        let config = try Config.decode(Data("{}".utf8))
        #expect(config.shotAfterCapture == .quickActions)
    }

    @Test func unknownActionPreservesOtherSettings() throws {
        let config = try Config.decode(Data(#"{"shotAfterCapture":"future","shotFolder":"/tmp/captures"}"#.utf8))
        #expect(config.shotAfterCapture == .quickActions)
        #expect(config.shotFolder == "/tmp/captures")
    }

    @Test func editorPreferenceRoundTrips() throws {
        var config = Config()
        config.shotAfterCapture = .editor
        let decoded = try Config.decode(JSONEncoder().encode(config))
        #expect(decoded.shotAfterCapture == .editor)
    }

    @MainActor
    @Test(arguments: [ShotAfterCapture.editor, .quickActions])
    func regionSelectionUsesTheConfiguredDestination(_ destination: ShotAfterCapture) throws {
        let model = AppModel()
        model.config.shotAfterCapture = destination
        var remembered: CGRect?
        var editorImage: NSImage?
        var closed = false
        let session = QuickShotSession(previousApp: nil, model: model, lastRegion: nil,
                                       rememberRegion: { remembered = $0.rect }, folder: { "/tmp" },
                                       onClose: { closed = true }, onEditor: { crop, _ in
            #expect(closed)
            editorImage = crop.image
        }, onFinish: { _, _ in Issue.record("The selection should not copy or save") })
        let window = try makeRegionWindow(in: session)
        defer { window.canvas.handle(.cancel) }
        let region = CGRect(x: 20, y: 30, width: 100, height: 80)

        #expect(editorImage == nil && !closed)
        window.canvas.select(region)

        if destination == .editor {
            let rep = try #require(editorImage?.representations.first)
            #expect(rep.pixelsWide == 100 && rep.pixelsHigh == 80)
            #expect(remembered == region && closed)
        } else {
            #expect(window.canvas.hasSelection)
            #expect(editorImage == nil && remembered == nil && !closed)
        }
    }

    @MainActor
    @Test(arguments: [false, true])
    func ocrSelectionDeliversOnlyOneResult(cancelled: Bool) throws {
        let model = AppModel()
        model.config.shotAfterCapture = .editor
        var images: [NSImage?] = []
        var closed = false
        let session = QuickShotSession(previousApp: nil, model: model, lastRegion: nil,
                                       rememberRegion: { _ in Issue.record("OCR should not replace the last screenshot") },
                                       folder: { "/tmp" }, onClose: { closed = true },
                                       onEditor: { _, _ in Issue.record("OCR should not open the editor") },
                                       onFinish: { _, _ in Issue.record("OCR should not copy or save the image") },
                                       onImage: { image in
            #expect(closed)
            images.append(image)
        })
        let window = try makeRegionWindow(in: session)

        #expect(window.canvas.hint?.accessibilityLabel()?.contains(String(localized: .shotCopyColorHint)) == false)
        #expect(images.isEmpty)
        if !cancelled { window.canvas.select(CGRect(x: 20, y: 30, width: 100, height: 80)) }
        window.canvas.handle(.cancel)

        #expect(closed && images.count == 1)
        if cancelled {
            #expect(images.first.flatMap { $0 } == nil)
        } else {
            let rep = try #require(images.first.flatMap { $0 }?.representations.first)
            #expect(rep.pixelsWide == 100 && rep.pixelsHigh == 80)
        }
    }

    @MainActor
    @Test func aClickOnTheDesktopDoesNotReadTheWholeDisplay() throws {
        var images: [NSImage?] = []
        let session = QuickShotSession(previousApp: nil, model: AppModel(), lastRegion: nil,
                                       rememberRegion: { _ in }, folder: { "/tmp" }, onClose: {},
                                       onEditor: { _, _ in }, onFinish: { _, _ in },
                                       onImage: { images.append($0) })
        let window = try makeRegionWindow(in: session)
        defer { window.canvas.handle(.cancel) }

        window.canvas.onSelectDisplay?(true)
        #expect(images.isEmpty && !window.canvas.hasSelection)
        window.canvas.handle(.selectDisplay)
        #expect(images.count == 1 && images.first.flatMap { $0 } != nil)
    }

    @MainActor
    @Test func windowEntryKeepsWindowSelectionWhenOpeningTheEditor() throws {
        let model = AppModel()
        model.config.shotAfterCapture = .editor
        var edited: ShotCrop?
        var closed = false
        let session = QuickShotSession(mode: .window, previousApp: nil, model: model, lastRegion: nil,
                                       rememberRegion: { _ in Issue.record("A window must not replace the last region") },
                                       folder: { "/tmp" }, onClose: { closed = true },
                                       onEditor: { crop, _ in
            #expect(closed)
            edited = crop
        }, onFinish: { _, _ in Issue.record("Unexpected copy or save") })
        let window = try makeRegionWindow(in: session)
        #expect(window.canvas.onWindowClick != nil)
        let result = try makeWindowCapture()
        session.presentWindowCapture(result, on: try #require(NSScreen.main))

        #expect(edited?.rect == CGRect(origin: .zero, size: result.bitmap.size))
        #expect(edited?.image.size == result.frame.size)
        #expect(session.windows.isEmpty)
    }

    @MainActor
    @Test(arguments: [false, true])
    func windowRequestReturnsOnlyTheWindowOrCancellation(cancelled: Bool) throws {
        var results: [NSImage?] = []
        let session = QuickShotSession(mode: .window, previousApp: nil, model: AppModel(), lastRegion: nil,
                                       rememberRegion: { _ in Issue.record("Unexpected region") },
                                       folder: { "/tmp" }, onClose: {},
                                       onEditor: { _, _ in Issue.record("Unexpected editor") },
                                       onFinish: { _, _ in Issue.record("Unexpected copy or save") },
                                       onImage: { results.append($0) })
        let window = try makeRegionWindow(in: session)
        let canvas = window.canvas
        #expect(canvas.onWindowClick != nil)
        #expect(canvas.hint?.accessibilityLabel() == String(localized: .shotSelectMultipleWindowsHint))
        canvas.handle(.selectDisplay)
        canvas.select(CGRect(x: 2, y: 2, width: 100, height: 60))
        #expect(results.isEmpty && !canvas.hasSelection)
        let result = try makeWindowCapture()
        if !cancelled { session.presentWindowCapture(result, on: try #require(NSScreen.main)) }
        canvas.handle(.cancel)
        #expect(results.count == 1)
        let bitmap = ShotBitmap(capture: results.first ?? nil)
        if cancelled { #expect(bitmap == nil) }
        else { #expect(bitmap?.size == result.bitmap.size) }
    }

    private func makeWindowCapture() throws -> ShotPlacedBitmap {
        let frame = CGRect(x: -14, y: 30, width: 140, height: 90)
        let context = try #require(ShotBitmap.whiteBackgroundContext(width: 280, height: 180))
        let bitmap = ShotBitmap(image: try #require(context.makeImage()), displaySize: frame.size)
        return ShotPlacedBitmap(bitmap: bitmap, frame: frame)
    }

    @MainActor
    private func makeRegionWindow(in session: QuickShotSession) throws -> QuickShotWindow {
        _ = NSApplication.shared
        let screen = try #require(NSScreen.main)
        let context = try #require(CGContext(
            data: nil, width: 320, height: 240, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let bitmap = ShotBitmap(image: try #require(context.makeImage()), displaySize: screen.frame.size)
        return session.addWindow(for: screen, bitmap: bitmap)
    }
}
