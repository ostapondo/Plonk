import AppKit

@MainActor
final class PinnedShotManager {
    private var pins: [PinnedShot] = []
    var visibleWindows: [NSWindow] { pins.map(\.panel) }

    var annotationDefaults: () -> AnnotationStyles = { Config().shotAnnotationStyles }
    var openEditor: PinnedShot.OpenEditor = { _, _ in false }
    var startStream: @MainActor (PinnedShotSource) async throws -> (PinnedShotStream, CGImage) = {
        try await PinnedShotStream.start(source: $0)
    }

    func pin(_ mode: ShotPinMode, source: PinnedShotSource, document: PinnedShotDocument) async -> Bool {
        guard let screen = source.screen, !Task.isCancelled else { return false }
        let initial = PinnedShotGeometry.Placement(frame: source.originalFrame, percent: 100)
        switch mode {
        case .still:
            return showStill(document, source: source, restoring: initial, on: screen)
        case .live:
            do {
                let (stream, image) = try await startStream(source)
                guard let screen = source.screen, !Task.isCancelled else {
                    stream.stop()
                    return false
                }
                show(
                    source: source, restoring: initial, on: screen, document: document,
                    image: image, contentSize: source.rect.size, stream: stream)
                return true
            } catch {
                return false
            }
        }
    }

    private func showStill(
        _ document: PinnedShotDocument, source: PinnedShotSource,
        restoring placement: PinnedShotGeometry.Placement, on screen: NSScreen
    ) -> Bool {
        guard let rendered = document.rendered(),
            let image = rendered.cgImage(forProposedRect: nil, context: nil, hints: nil)
        else { return false }
        show(
            source: source, restoring: placement, on: screen, document: document,
            image: image, contentSize: rendered.size, stream: nil)
        return true
    }

    private func show(
        source: PinnedShotSource, restoring placement: PinnedShotGeometry.Placement, on screen: NSScreen,
        document: PinnedShotDocument, image: CGImage, contentSize: CGSize, stream: PinnedShotStream?
    ) {
        let geometry = PinnedShotGeometry(originalSize: contentSize, workArea: screen.visibleFrame)
        let topLeft = CGPoint(x: placement.frame.minX, y: placement.frame.maxY)
        let fitted = geometry.place(placement.percent, at: topLeft, anchor: .topLeft)
        let pin = PinnedShot(
            source: source, placement: fitted, document: document,
            firstFrame: image, contentSize: contentSize, stream: stream,
            annotationDefaults: annotationDefaults,
            onUnpin: { [weak self] document, saved in
                guard let self else { return false }
                return openEditor(document) { [weak self] updated in
                    let center = CGPoint(x: saved.frame.midX, y: saved.frame.midY)
                    guard let self, let target = ScreenIdentity.screen(at: center) else { return false }
                    return showStill(updated, source: source, restoring: saved, on: target)
                }
            },
            onClose: { [weak self] closed in
                self?.pins.removeAll { $0 === closed }
            })
        pins.append(pin)
        pin.panel.show()
    }
}
