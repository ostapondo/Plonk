import AppKit
import Testing
@testable import plonk

@MainActor
struct PinnedShotTests {
    @Test func failedUnpinLeavesTheSameDocumentAndPlacementAvailableToRetry() throws {
        var attempts = 0
        var closes = 0
        let pin = try makePin { document, placement in
            attempts += 1
            #expect(document.image.size == CGSize(width: 80, height: 70))
            #expect(document.history.canUndo && document.history.canRedo)
            #expect(document.hasUnsavedAnnotations)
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
        #expect(sections[0].map(\.keyEquivalent) == (mode == .still ? ["w", "t"] : ["w"]))
        #expect(sections[0].first?.keyEquivalentModifierMask == .command)
        #expect(sections[1].map(\.tag) == [50, 100, 150])
        #expect(sections[2].filter { $0.state == .on }.map { $0.representedObject as? String } == [mode.rawValue])
        if mode == .still { #expect(sections[0].last?.keyEquivalentModifierMask == []) }
    }

    private func makePin(mode: ShotPinMode = .still,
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
        var history = AnnotationHistory()
        for kind in [Annotation.Kind.rectangle, .line] {
            history.begin(kind, at: CGPoint(x: 0.1, y: 0.2), color: 0, width: 0.02)
            history.end(at: CGPoint(x: 0.6, y: 0.8))
        }
        history.undo()
        let crop = try #require(ShotCrop(bitmap: bitmap, rect: pixels, history: history))
        let region = CGRect(origin: .zero, size: size)
        let source = try #require(PinnedShotSource(displayID: 42, displayFrame: region,
                                                  bitmapSize: bitmap.size, pixelSelection: pixels))
        let document = PinnedShotDocument(crop: crop, annotation: ShotAnnotationState(defaults: .init()))
        let placement = PinnedShotGeometry.Placement(frame: CGRect(x: 80, y: 90, width: 120, height: 105), percent: 150)
        return PinnedShot(source: source, placement: placement, document: document, firstFrame: image,
                          stream: mode == .live ? PinnedShotStream() : nil, annotationDefaults: { .init() },
                          folder: { "/tmp" }, onSave: { _ in }, onUnpin: onUnpin, onClose: onClose)
    }
}
