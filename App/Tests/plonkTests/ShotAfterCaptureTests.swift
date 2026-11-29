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
        _ = NSApplication.shared
        let screen = try #require(NSScreen.main)
        let context = try #require(CGContext(
            data: nil, width: 320, height: 240, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let bitmap = ShotBitmap(image: try #require(context.makeImage()), displaySize: screen.frame.size)
        let model = AppModel()
        model.config.shotAfterCapture = destination
        var remembered: CGRect?
        var editorImage: NSImage?
        var closed = false
        let session = QuickShotSession(previousApp: nil, model: model, lastRegion: nil,
                                       rememberRegion: { remembered = $0.rect }, folder: { "/tmp" },
                                       onClose: { closed = true }, onEditor: { image, _, _ in
            #expect(closed)
            editorImage = image
        }, onFinish: { _, _ in Issue.record("The selection should not copy or save") })
        let window = session.addWindow(for: screen, bitmap: bitmap, fixed: false)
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
}
