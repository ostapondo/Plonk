import AppKit
import Testing
@testable import plonk

@MainActor
struct PinnedShotManagerTests {
    @Test func livePinKeepsTheMarksDrawnInQuickActions() async throws {
        _ = NSApplication.shared
        let screen = try #require(NSScreen.main)
        let displayID = try #require(ScreenIdentity.displayID(for: screen))
        let size = CGSize(width: 80, height: 70)
        let context = try #require(CGContext(data: nil, width: 160, height: 140, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let image = try #require(context.makeImage())
        let bitmap = ShotBitmap(image: image, displaySize: size)
        let pixels = CGRect(origin: .zero, size: bitmap.size)
        var interaction = AnnotationInteraction()
        interaction.begin(.regionHighlight, at: CGPoint(x: 0.1, y: 0.2), color: 0, width: 0.02)
        interaction.end(at: CGPoint(x: 0.6, y: 0.8))
        interaction.commitText(.text(at: CGPoint(x: 0.2, y: 0.3), content: "Note", style: AnnotationStyles().text,
                                 captureWidth: size.width))
        let crop = try #require(ShotCrop(bitmap: bitmap, rect: pixels, history: interaction.history))
        let document = PinnedShotDocument(crop: crop, annotation: ShotAnnotationState(defaults: .init()))
        let region = CGRect(x: screen.frame.minX, y: screen.frame.minY, width: size.width, height: size.height)
        let source = try #require(PinnedShotSource(displayID: displayID, displayFrame: region,
                                                  bitmapSize: bitmap.size, pixelSelection: pixels))

        let manager = PinnedShotManager()
        manager.startStream = { _ in (PinnedShotStream(), image) }
        var unpinned: [Annotation.Kind] = []
        manager.openEditor = { document, _ in
            unpinned = document.history.annotations.map(\.kind)
            return false
        }
        #expect(await manager.pin(.live, source: source, document: document))
        let panel = try #require(manager.visibleWindows.first as? PinnedShotPanel)
        defer { panel.close() }
        #expect(panel.mode == .live)
        let surface = try #require(panel.contentView as? PinnedShotSurface)
        #expect(surface.annotationImage != nil)
        panel.onUnpin?()
        #expect(unpinned == [.regionHighlight, .text])
    }
}
