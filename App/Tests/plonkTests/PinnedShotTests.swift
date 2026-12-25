import AppKit
import Testing
@testable import plonk

@MainActor
struct PinnedShotTests {
    @Test(arguments: [ShotPinMode.still, .live])
    func failedUnpinLeavesTheDocumentAndPlacementAvailableToRetry(_ mode: ShotPinMode) throws {
        var attempts = 0
        var closes = 0
        let pin = try makePin(mode: mode) { document, placement in
            attempts += 1
            #expect(document.image.size == CGSize(width: 80, height: 70))
            #expect(document.history.canUndo && document.history.canRedo)
            #expect(document.hasUnsavedAnnotations)
            let original = document.image.representations.first as? NSBitmapImageRep
            #expect(original?.colorAt(x: 0, y: 0)?.alphaComponent == (mode == .live ? 1 : 0))
            var history = document.history
            history.redo()
            #expect(history.annotations.map(\.kind) == [.rectangle, .line])
            #expect(placement.percent == 150 && placement.frame.size == CGSize(width: 120, height: 105))
            return attempts == 2
        } onClose: { _ in
            closes += 1
        }

        for _ in 1...2 {
            let menu = try #require(pin.panel.makeMenu?())
            menu.performActionForItem(at: 1)
            #expect(closes == attempts - 1)
        }
        #expect(attempts == 2 && closes == 1)
    }

    @Test(arguments: [ShotPinMode.still, .live])
    func menuShowsTheCurrentModeAndActionsForThisPin(_ mode: ShotPinMode) throws {
        let pin = try makePin(mode: mode, onUnpin: { _, _ in false }, onClose: { _ in })
        defer { pin.panel.close() }
        let menu = try #require(pin.panel.makeMenu?())
        let sections = menu.items.split(whereSeparator: \.isSeparatorItem)
        #expect(sections.count == 3)
        #expect(sections[0].map(\.keyEquivalent) == ["w", "t"])
        #expect(sections[0].first?.keyEquivalentModifierMask == .command)
        #expect(sections[1].map(\.tag) == [50, 100, 150])
        #expect(sections[2].filter { $0.state == .on }.map { $0.representedObject as? String } == [mode.rawValue])
        #expect(sections[0].last?.keyEquivalentModifierMask == [])
    }

    @Test func unpinningADirectLiveCaptureFreezesTheCurrentFrame() throws {
        var opened = false
        let pin = try makePin(mode: .live, includesDocument: false) { document, _ in
            let frame = document.image.representations.first as? NSBitmapImageRep
            #expect(frame?.colorAt(x: 0, y: 0)?.alphaComponent == 1)
            #expect(!document.history.canUndo && !document.history.canRedo)
            opened = true
            return true
        } onClose: { _ in }
        pin.panel.onUnpin?()
        #expect(opened)
    }

    @Test func freezingALiveFrameKeepsMosaicsInTheirRelativePositionsAfterRedo() throws {
        let context = try #require(CGContext(data: nil, width: 200, height: 160, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let frame = try #require(context.makeImage())
        let bitmap = ShotBitmap(image: frame, displaySize: CGSize(width: 200, height: 160))
        let cropRect = CGRect(x: 20, y: 24, width: 100, height: 80)
        var interaction = AnnotationInteraction()
        interaction.beginMosaic(at: CGPoint(x: 0.25, y: 0.25), blockSize: 4)
        interaction.end(at: CGPoint(x: 0.75, y: 0.75), mosaicSource: ShotMosaicSource(bitmap: bitmap, viewport: cropRect))
        #expect(interaction.canUndo)
        interaction.undo()
        let crop = try #require(ShotCrop(bitmap: bitmap, rect: cropRect, history: interaction.history))
        let previous = PinnedShotDocument(crop: crop, annotation: ShotAnnotationState(defaults: .init()))
        let snapshot = try #require(PinnedShotDocument(frame: frame, displaySize: cropRect.size,
                                                       preserving: previous, defaults: { .init() }))
        var restored = snapshot.history
        restored.redo()
        #expect(restored.annotations.first?.mosaic?.rect == CGRect(x: 50, y: 40, width: 100, height: 80))
    }

    @Test(arguments: [false, true])
    func closingAnAnnotatedPinClosesImmediately(_ fromMenu: Bool) throws {
        var closes = 0
        let pin = try makePin(onUnpin: { _, _ in false }, onClose: { _ in closes += 1 })
        if fromMenu {
            let menu = try #require(pin.panel.makeMenu?())
            menu.performActionForItem(at: 0)
        } else {
            pin.panel.performClose(nil)
        }
        #expect(closes == 1)
        #expect(pin.panel.attachedSheet == nil)
    }

    @Test func livePinShowsExistingAnnotationsOverItsFrame() throws {
        let pin = try makePin(mode: .live, onUnpin: { _, _ in false }, onClose: { _ in })
        defer { pin.panel.close() }
        let surface = try #require(pin.panel.contentView as? PinnedShotSurface)
        let image = try #require(surface.annotationImage)
        let overlay = NSBitmapImageRep(cgImage: image)
        #expect(overlay.pixelsWide == 160 && overlay.pixelsHigh == 140)
        #expect(overlay.colorAt(x: 16, y: 70)?.alphaComponent == 1)
        #expect(overlay.colorAt(x: 4, y: 70)?.alphaComponent == 0)

        let menu = try #require(pin.panel.makeMenu?())
        let still = try #require(menu.items.firstIndex { ($0.representedObject as? String) == ShotPinMode.still.rawValue })
        menu.performActionForItem(at: still)
        #expect(pin.panel.mode == .still)
        #expect(surface.annotationImage == nil)
    }

    private func makePin(mode: ShotPinMode = .still, includesDocument: Bool = true,
                         onUnpin: @escaping (PinnedShotDocument, PinnedShotGeometry.Placement) -> Bool,
                         onClose: @escaping (PinnedShot) -> Void) throws -> PinnedShot {
        _ = NSApplication.shared
        let size = CGSize(width: 80, height: 70)
        let context = try #require(CGContext(data: nil, width: 160, height: 140, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let image = try #require(context.makeImage())
        let bitmap = ShotBitmap(image: image, displaySize: size)
        let pixels = CGRect(origin: .zero, size: bitmap.size)
        var interaction = AnnotationInteraction()
        for kind in [Annotation.Kind.rectangle, .line] {
            interaction.begin(kind, at: CGPoint(x: 0.1, y: 0.2), color: 0, width: 0.02)
            interaction.end(at: CGPoint(x: 0.6, y: 0.8))
        }
        interaction.undo()
        let crop = try #require(ShotCrop(bitmap: bitmap, rect: pixels, history: interaction.history))
        let region = CGRect(origin: .zero, size: size)
        let source = try #require(PinnedShotSource(displayID: 42, displayFrame: region,
                                                  bitmapSize: bitmap.size, pixelSelection: pixels))
        let document = includesDocument ? PinnedShotDocument(crop: crop, annotation: ShotAnnotationState(defaults: .init())) : nil
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(pixels)
        let firstFrame = mode == .live ? try #require(context.makeImage()) : image
        let placement = PinnedShotGeometry.Placement(frame: CGRect(x: 80, y: 90, width: 120, height: 105), percent: 150)
        return PinnedShot(source: source, placement: placement, document: document, firstFrame: firstFrame, contentSize: size,
                          stream: mode == .live ? PinnedShotStream() : nil, annotationDefaults: { .init() },
                          onUnpin: onUnpin, onClose: onClose)
    }
}
