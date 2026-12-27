import AppKit

@MainActor
final class QuickShotDelivery {
    typealias Pin = @MainActor (ShotPinMode, PinnedShotSource, PinnedShotDocument) async -> Bool

    let pinMode: ShotPinMode?
    private let onPin: Pin?
    private var pinTask: Task<Void, Never>?
    var isPinPending: Bool { pinTask != nil }

    private let folder: () -> String
    private let annotation: ShotAnnotationState
    private let rememberRegion: (ShotRegionRecord) -> Void
    private let onEditor: (ShotCrop, ShotAnnotationState) -> Void
    private let onRecognize: (NSImage) -> Void
    private let onFinish: (Bool, String?) -> Void
    private let afterCapture: ShotAfterCapture
    private var onImage: ((NSImage?) -> Void)?
    /// Ends the session; the argument says whether focus goes back to the previous app.
    var close: (Bool) -> Void = { _ in }
    var isOpen: () -> Bool = { false }
    var allowsColorCopy: Bool { onImage == nil }
    var completesOnSelect: Bool { onImage != nil || afterCapture == .editor }

    init(
        folder: @escaping () -> String, annotation: ShotAnnotationState,
        rememberRegion: @escaping (ShotRegionRecord) -> Void,
        onEditor: @escaping (ShotCrop, ShotAnnotationState) -> Void,
        onRecognize: @escaping (NSImage) -> Void,
        onFinish: @escaping (Bool, String?) -> Void,
        afterCapture: ShotAfterCapture, onImage: ((NSImage?) -> Void)?,
        pinMode: ShotPinMode?, onPin: Pin?
    ) {
        self.folder = folder
        self.annotation = annotation
        self.rememberRegion = rememberRegion
        self.onEditor = onEditor
        self.onRecognize = onRecognize
        self.onFinish = onFinish
        self.afterCapture = afterCapture
        self.onImage = onImage
        self.pinMode = afterCapture == .quickActions && onImage == nil && onPin != nil ? pinMode : nil
        self.onPin = onPin
    }

    func completeSelection(_ crop: ShotCrop?, on display: ShotRegionRecord.Display?) {
        guard let crop else {
            close(true)
            HUD.shared.show(.shotCaptureFailed)
            return
        }
        if let onImage {
            self.onImage = nil
            close(true)
            onImage(crop.image)
        } else {
            openEditor(crop, on: display)
        }
    }

    func cancelPendingCapture() {
        pinTask?.cancel()
        pinTask = nil
        let completion = onImage
        onImage = nil
        completion?(nil)
    }

    func perform(_ action: QuickShotOutput, crop: ShotCrop, in window: QuickShotWindow) {
        guard !isPinPending else { return }
        switch action {
        case .recognize:
            guard let image = render(crop) else { return }
            remember(crop, in: window)
            close(true)
            onRecognize(image)
        case .pin:
            pin(crop, in: window)
        case .editor:
            openEditor(crop, on: window.regionDisplay, region: window.scrollRegion)
        case .copy:
            guard let image = render(crop) else { return }
            guard ScreenshotManager.copyToClipboard(image) else {
                HUD.shared.show(.shotCopyFailed)
                return
            }
            remember(crop, in: window)
            close(true)
            onFinish(true, nil)
        case .save:
            save(crop, in: window, to: .folder(folder()))
        case .saveAs:
            guard window.attachedSheet == nil else { return }
            let panel = ShotSavePanel.make(in: folder())
            // The panels take keys without activating Plonk; an ordinary sheet does not.
            NSApp.activate(ignoringOtherApps: true)
            panel.beginSheetModal(for: window) { [weak self, weak window] response in
                // Another display may have taken the selection while the sheet was up.
                guard let self, let window, isOpen(), window.canvas.hasSelection, response == .OK,
                    let url = panel.url
                else { return }
                save(crop, in: window, to: .path(url.path))
            }
        }
    }

    private func pin(_ crop: ShotCrop, in window: QuickShotWindow) {
        guard let pinMode, let onPin, let source = window.pinSource(for: crop) else { return }
        let document = PinnedShotDocument(crop: crop, annotation: annotation)
        pinTask = Task { [weak self, weak window] in
            guard !Task.isCancelled else { return }
            let shown = await onPin(pinMode, source, document)
            guard let self, let window, isOpen(), !Task.isCancelled else { return }
            pinTask = nil
            if shown {
                remember(crop, in: window)
                close(true)
            } else {
                HUD.shared.show(.shotCaptureFailed)
            }
        }
    }

    private func render(_ crop: ShotCrop) -> NSImage? {
        let image = crop.rendered()
        if image == nil { HUD.shared.show(.shotEditorRenderFailed) }
        return image
    }

    private func save(_ crop: ShotCrop, in window: QuickShotWindow, to destination: ScreenshotManager.Destination) {
        guard let image = render(crop) else { return }
        guard let path = ScreenshotManager.save(image, to: destination) else {
            HUD.shared.show(.shotEditorWriteFailed)
            return
        }
        remember(crop, in: window)
        close(true)
        onFinish(false, path)
    }

    private func openEditor(_ crop: ShotCrop, on display: ShotRegionRecord.Display?, region: CGRect? = nil) {
        remember(crop, on: display, region: region)
        close(false)
        onEditor(crop, annotation)
    }

    private func remember(_ crop: ShotCrop, in window: QuickShotWindow) {
        remember(crop, on: window.regionDisplay, region: window.scrollRegion)
    }

    private func remember(_ crop: ShotCrop, on display: ShotRegionRecord.Display?, region: CGRect? = nil) {
        guard let display else { return }
        rememberRegion(ShotRegionRecord(display: display, rect: region ?? crop.rect))
    }
}
