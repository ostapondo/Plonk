import AppKit

struct PinnedShotSource {
    let displayID: CGDirectDisplayID
    // ScreenCaptureKit source coordinates start at the top-left of this display.
    let rect: CGRect
    let originalFrame: CGRect

    init?(displayID: CGDirectDisplayID, displayFrame: CGRect, bitmapSize: CGSize, pixelSelection: CGRect) {
        guard !displayFrame.isEmpty, bitmapSize.width > 0, bitmapSize.height > 0, !pixelSelection.isEmpty,
              CGRect(origin: .zero, size: bitmapSize).contains(pixelSelection) else { return nil }
        self.displayID = displayID
        rect = ShotSelection(pixels: bitmapSize, view: displayFrame.size).viewRect(pixelSelection)
        originalFrame = CGRect(x: displayFrame.minX + rect.minX, y: displayFrame.maxY - rect.maxY,
                               width: rect.width, height: rect.height)
    }

    var screen: NSScreen? { NSScreen.screens.first { ScreenIdentity.displayID(for: $0) == displayID } }
}
