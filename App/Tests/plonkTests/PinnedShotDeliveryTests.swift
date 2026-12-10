import AppKit
import Testing
@testable import plonk

@MainActor
struct PinnedShotDeliveryTests {
    private let selected = CGRect(x: 20, y: 30, width: 100, height: 80)

    @Test(.timeLimit(.minutes(1)))
    func pinWaitsForPresentationAndDeliversTheFinalSelectionOnce() async throws {
        let (started, didStart) = AsyncStream<Void>.makeStream()
        let (presentation, didPresent) = AsyncStream<Bool>.makeStream()
        let (closed, didClose) = AsyncStream<Void>.makeStream()
        let model = AppModel()
        model.config.shotPinMode = .live
        var remembered: CGRect?
        var attempts = 0
        let session = QuickShotSession(previousApp: nil, model: model, lastRegion: nil,
                                       rememberRegion: { remembered = $0.rect }, folder: { "/tmp" },
                                       onClose: { didClose.yield(()) }, onEditor: { _, _ in },
                                       onFinish: { _, _ in }, pinMode: model.config.shotPinMode) { mode, source, document in
            attempts += 1
            #expect(mode == .live)
            #expect(source.rect.size == document.image.size)
            #expect(document.mosaicSource.viewport == selected)
            didStart.yield(())
            return await presentation.first { _ in true } == true
        }
        let window = try makeWindow(in: session)
        defer { window.canvas.handle(.cancel) }
        model.config.shotPinMode = .still

        window.canvas.handle(.pin)
        #expect(attempts == 0)
        window.canvas.select(selected)
        window.canvas.handle(.pin)
        _ = await started.first { _ in true }
        #expect(window.canvas.hasSelection)
        #expect(window.isPinPending())
        #expect(remembered == nil)
        window.canvas.handle(.pin)

        didPresent.yield(true)
        _ = await closed.first { _ in true }
        #expect(attempts == 1)
        #expect(!window.isPinPending())
        #expect(remembered == selected)
    }

    @Test(.timeLimit(.minutes(1)))
    func cancellingWhileWaitingIgnoresACompletedPresentation() async throws {
        let (started, didStart) = AsyncStream<Void>.makeStream()
        let (presentation, didPresent) = AsyncStream<Void>.makeStream()
        let (returned, didReturn) = AsyncStream<Bool>.makeStream()
        var closes = 0
        let session = QuickShotSession(previousApp: nil, model: AppModel(), lastRegion: nil,
                                       rememberRegion: { _ in Issue.record("Cancelled pins must not remember a selection") },
                                       folder: { "/tmp" }, onClose: { closes += 1 },
                                       onEditor: { _, _ in }, onFinish: { _, _ in }, pinMode: .live) { _, _, _ in
            didStart.yield(())
            _ = await presentation.first { _ in true }
            didReturn.yield(Task.isCancelled)
            return true
        }
        let window = try makeWindow(in: session)
        window.canvas.select(selected)
        window.canvas.handle(.pin)
        _ = await started.first { _ in true }
        window.canvas.handle(.cancel)
        didPresent.yield(())
        #expect(await returned.first { _ in true } == true)
        #expect(closes == 1)
    }

    @Test func outputIsUnavailableForDirectEditorAndTextRecognition() throws {
        for isText in [true, false] {
            let model = AppModel()
            model.config.shotAfterCapture = isText ? .quickActions : .editor
            let session = QuickShotSession(previousApp: nil, model: model, lastRegion: nil,
                                           rememberRegion: { _ in }, folder: { "/tmp" }, onClose: {},
                                           onEditor: { _, _ in }, onFinish: { _, _ in },
                                           onImage: isText ? { _ in } : nil, pinMode: .still) { _, _, _ in
                Issue.record("Only Region Quick Actions should deliver a pin")
                return false
            }
            let window = try makeWindow(in: session)
            window.canvas.select(selected)
            window.canvas.handle(.pin)
            #expect(!window.isPinPending())
        }
    }

    private func makeWindow(in session: QuickShotSession) throws -> QuickShotWindow {
        _ = NSApplication.shared
        let screen = try #require(NSScreen.main)
        let context = try #require(CGContext(data: nil, width: 320, height: 240, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let bitmap = ShotBitmap(image: try #require(context.makeImage()), displaySize: screen.frame.size)
        return session.addWindow(for: screen, bitmap: bitmap, fixed: false)
    }
}
