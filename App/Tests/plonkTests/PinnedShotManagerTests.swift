import AppKit
import Testing
@testable import plonk

@MainActor
struct PinnedShotManagerTests {
    @Test(arguments: [ShotPinMode.still, .live])
    func stillPinFitsTheWholeCompositionAndRepinsAtTheUpdatedSize(_ mode: ShotPinMode) async throws {
        _ = NSApplication.shared
        let screen = try #require(NSScreen.main)
        let displayID = try #require(ScreenIdentity.displayID(for: screen))
        let area = screen.visibleFrame
        let size = CGSize(width: 160, height: 120)
        let context = try #require(CGContext(data: nil, width: 320, height: 240, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let image = try #require(context.makeImage())
        let bitmap = ShotBitmap(image: image, displaySize: size)
        let pixels = CGRect(origin: .zero, size: bitmap.size)
        let region = CGRect(x: area.minX + 20, y: area.maxY - size.height - 30, width: size.width, height: size.height)
        let source = try #require(PinnedShotSource(displayID: displayID, displayFrame: region,
                                                  bitmapSize: bitmap.size, pixelSelection: pixels))
        var history = AnnotationHistory()
        var mark = history.placeStep(at: CGPoint(x: 0.5, y: 0.5), color: .red, captureWidth: size.width)
        mark.step?.note = Array(repeating: "A line of notes", count: 6).joined(separator: "\n")
        history.commitText(mark)
        let crop = try #require(ShotCrop(bitmap: bitmap, rect: pixels, history: history))
        let document = PinnedShotDocument(crop: crop, annotation: ShotAnnotationState(defaults: .init()))
        let rendered = try #require(document.rendered())
        #expect(rendered.size.width == size.width + 288)
        #expect(rendered.size.height > size.height)

        let manager = PinnedShotManager()
        defer { manager.visibleWindows.forEach { $0.close() } }
        manager.startStream = { _ in (PinnedShotStream(), image) }
        var unpinned: (document: PinnedShotDocument, repin: PinnedShot.Repin)?
        manager.openEditor = { document, repin in
            unpinned = (document, repin)
            return true
        }
        #expect(await manager.pin(mode, source: source, document: document))
        let panel = try #require(manager.visibleWindows.first as? PinnedShotPanel)
        if mode == .live {
            #expect(panel.originalSize == size)
            let menu = try #require(panel.makeMenu?())
            let still = try #require(menu.items.firstIndex { ($0.representedObject as? String) == ShotPinMode.still.rawValue })
            menu.performActionForItem(at: still)
        }
        #expect(panel.mode == .still)
        #expect(panel.originalSize == rendered.size)
        let geometry = PinnedShotGeometry(originalSize: rendered.size, workArea: area)
        let topLeft = CGPoint(x: region.minX, y: region.maxY)
        let initial = geometry.place(100, at: topLeft, anchor: .topLeft)
        #expect(abs(panel.frame.width - initial.frame.width) <= 1)
        #expect(abs(panel.frame.height - initial.frame.height) <= 1)

        let center = CGPoint(x: panel.frame.midX, y: panel.frame.midY)
        let zoomed = geometry.place(50, at: center, anchor: .center)
        panel.zoomToPreset(50)
        #expect(abs(panel.frame.width - zoomed.frame.width) <= 1)
        #expect(abs(panel.frame.height - zoomed.frame.height) <= 1)

        panel.onUnpin?()
        let editor = try #require(unpinned)
        #expect(editor.document.image.size == size)
        var updated = editor.document
        updated.history.undo()
        #expect(editor.repin(updated))
        let repinned = try #require(manager.visibleWindows.first as? PinnedShotPanel)
        #expect(repinned.originalSize == size)
    }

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
