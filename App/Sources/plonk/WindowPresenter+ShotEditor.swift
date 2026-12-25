import AppKit
import SwiftUI

extension WindowPresenter {
    @discardableResult
    func showShotEditor(image: NSImage, history: AnnotationHistory = .init(), annotation: ShotAnnotationState? = nil,
                        selectedID: UUID? = nil, mosaicSource: ShotMosaicSource? = nil, textDraft: ShotTextDraft? = nil,
                        scrollable: Bool = false, onRepin: ((AnnotationHistory) -> Bool)? = nil) -> Bool {
        if onRepin != nil, let open = shotEditor {
            // The open editor may hold unsaved marks, so the pin waits and stays where it is.
            NSApp.activate(ignoringOtherApps: true)
            open.deminiaturize(nil)
            open.makeKeyAndOrderFront(nil)
            HUD.shared.show(.shotPinEditorOpen)
            return false
        }
        shotEditor?.close()
        let window = NSWindow(
            contentRect: .zero,
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false
        )
        window.title = String(localized: .windowScreenshot)
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        window.contentMinSize = ShotEditorView.minimumSize
        window.isReleasedWhenClosed = false
        window.delegate = self
        let repin = onRepin.map { perform in
            { [weak window] (history: AnnotationHistory) in
                guard perform(history) else { return false }
                window?.close()
                return true
            }
        }
        window.contentViewController = NSHostingController(
            rootView: ShotEditorView(model: model, image: image, history: history, annotation: annotation,
                                     selectedID: selectedID, mosaicSource: mosaicSource, textDraft: textDraft,
                                     scrollable: scrollable,
                                     defaultFolder: shotFolder(),
                                     onRepin: repin) {
                [weak self] copied, path in
                self?.shotEditor?.close()
                self?.onShotFinished?(copied, path)
            }
        )
        window.setContentSize(ShotEditorView.initialSize(for: image.size))
        shotEditor = window
        present(window)
        guard window.isVisible else {
            window.close()
            return false
        }
        return true
    }
}
