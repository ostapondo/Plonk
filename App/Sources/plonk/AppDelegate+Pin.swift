import AppKit

extension AppDelegate {
    @MainActor func makePinnedShotManager() -> PinnedShotManager {
        let manager = PinnedShotManager()
        manager.annotationDefaults = { [weak self] in self?.store.config.shotAnnotationStyles ?? Config().shotAnnotationStyles }
        manager.folder = { [weak self] in self?.store.config.shotFolder ?? Config().shotFolder }
        manager.onSave = { [weak self] in self?.finishShot(copied: false, path: $0) }
        manager.openEditor = { [weak self] document, repin in
            self?.presenter.showShotEditor(image: document.image, history: document.history,
                                           annotation: document.annotation, mosaicSource: document.mosaicSource,
                                           onRepin: { history in
                var updated = document
                updated.history = history
                return repin(updated)
            }) ?? false
        }
        return manager
    }

    var pinnedWindows: [NSWindow] { MainActor.assumeIsolated { pins.visibleWindows } }
}
