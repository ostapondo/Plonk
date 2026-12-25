import AppKit

final class QuickShotWindow: NSPanel {
    private(set) var canvas: QuickShotCanvas
    let safeArea: CGRect
    private var canvasAppearance: (background: NSColor, opaque: Bool)?
    private(set) var scrollRegion: CGRect?
    /// Region captures only: a window capture has no boundary to line up.
    let magnifier: QuickShotMagnifier?
    /// What a region copied, saved or opened from here is keyed to: the display and its geometry now.
    let regionDisplay: ShotRegionRecord.Display?
    /// The last region used, in pixels, when it was taken on this display as it is now.
    let restorableRegion: CGRect?
    var onRegionPointerChange: ((CGPoint) -> Void)?
    private var interactingWithStyle = false
    private let pinDisplayID: CGDirectDisplayID?
    var isPinPending: () -> Bool = { false }

    /// `regionDisplay` is nil for a window capture, which never offers or keeps a region.
    init(frame: CGRect, visibleFrame visible: CGRect, bitmap: ShotBitmap, previewFrame: CGRect? = nil,
         model: AppModel, annotation: ShotAnnotationState, regionDisplay: ShotRegionRecord.Display? = nil,
         lastRegion: ShotRegionRecord? = nil, selectionMode: QuickShotSelectionMode = .region,
         allowsColorCopy: Bool = true, pinMode: ShotPinMode? = nil,
         pinDisplayID: CGDirectDisplayID? = nil, allowsScrolling: Bool = false) {
        safeArea = CGRect(x: visible.minX - frame.minX, y: frame.maxY - visible.maxY,
                              width: visible.width, height: visible.height)
        let fixed = previewFrame != nil
        canvas = QuickShotCanvas(bitmap: bitmap, size: frame.size, safeArea: safeArea, previewFrame: previewFrame,
                                 allowsRegion: selectionMode.allowsRegion, model: model,
                                 annotation: annotation, pinMode: pinMode, allowsScrolling: allowsScrolling)
        self.pinDisplayID = pinDisplayID
        magnifier = fixed ? nil : QuickShotMagnifier(image: bitmap.image)
        self.regionDisplay = fixed || !selectionMode.keepsRegion ? nil : regionDisplay
        restorableRegion = lastRegion?.rect(on: self.regionDisplay)
        if let hint = canvas.hint {
            var tips: [LocalizedStringResource] = []
            if selectionMode.allowsRegion { tips.append(.shotSelectDisplayHint) }
            if selectionMode.allowsWindows { tips.append(.shotSelectMultipleWindowsHint) }
            if restorableRegion != nil { tips.append(.shotRestoreRegionHint) }
            if allowsColorCopy { tips.append(.shotCopyColorHint) }
            hint.setTips(tips)
        }
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        setFrame(frame, display: false)
        if fixed {
            isOpaque = false
            backgroundColor = .clear
            hasShadow = false
        }
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        animationBehavior = .none
        level = .screenSaver
        acceptsMouseMovedEvents = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        contentView = canvas
        if let magnifier { canvas.addSubview(magnifier) }
        initialFirstResponder = canvas
    }

    override var canBecomeKey: Bool { contentView === canvas || contentView is ScrollShotView }

    func showScrollOverlay(_ view: ScrollShotView?) {
        if canvasAppearance == nil { canvasAppearance = (backgroundColor, isOpaque) }
        backgroundColor = .clear
        isOpaque = false
        ignoresMouseEvents = true
        contentView = view ?? NSView(frame: canvas.bounds)
        initialFirstResponder = view
    }

    func restoreCanvas() {
        ignoresMouseEvents = false
        if let canvasAppearance {
            backgroundColor = canvasAppearance.background
            isOpaque = canvasAppearance.opaque
            self.canvasAppearance = nil
        }
        contentView = canvas
        initialFirstResponder = canvas
    }

    func showScrollResult(_ bitmap: ShotBitmap, region: CGRect, model: AppModel, annotation: ShotAnnotationState) {
        scrollRegion = region
        let result = QuickShotCanvas(bitmap: bitmap, size: canvas.bounds.size, safeArea: safeArea,
                                     model: model, annotation: annotation, scrollableResult: true)
        result.onCancel = canvas.onCancel
        result.onOutput = canvas.onOutput
        canvas = result
        restoreCanvas()
    }

    func show() {
        canvas.layoutSubtreeIfNeeded()
        display()
        orderFrontRegardless()
    }

    func focusCanvas() {
        makeKey()
        makeFirstResponder(canvas)
    }

    func canvasPoint(at screenPoint: CGPoint) -> CGPoint {
        canvas.convert(convertPoint(fromScreen: screenPoint), from: nil)
    }

    func pinSource(for crop: ShotCrop) -> PinnedShotSource? {
        guard let pinDisplayID, let regionDisplay else { return nil }
        return PinnedShotSource(displayID: pinDisplayID, displayFrame: frame,
                                bitmapSize: regionDisplay.pixels, pixelSelection: crop.rect)
    }

    override func sendEvent(_ event: NSEvent) {
        if contentView !== canvas {
            super.sendEvent(event)
            return
        }
        switch event.type {
        case .leftMouseDown, .leftMouseDragged, .leftMouseUp, .rightMouseDown, .rightMouseUp:
            if isPinPending() { return }
        default: break
        }
        if event.type == .leftMouseDown, attachedSheet == nil {
            interactingWithStyle = canvas.handlesStyleClick(at: event.locationInWindow)
            if !interactingWithStyle, canvas.selectDimension(at: event.locationInWindow) { return }
        }
        super.sendEvent(event)
        if event.type == .leftMouseUp, interactingWithStyle {
            interactingWithStyle = false
            canvas.restoreFocusAfterStyleClick()
        }
        switch event.type {
        case .leftMouseDown, .leftMouseDragged, .leftMouseUp:
            onRegionPointerChange?(convertPoint(toScreen: event.locationInWindow))
        default:
            break
        }
    }

    func shortcut(for event: NSEvent) -> ShotKeyCommand? {
        guard attachedSheet == nil, !(firstResponder is NSTextView) else { return nil }
        let command = ShotKeyCommand(event: event)
        if !canvas.hasSelection || firstResponder === canvas || firstResponder === self { return command }
        return command == .cancel ? command : nil
    }
}

extension ShotRegionRecord.Display {
    /// The display a region is taken on, and the geometry it has now.
    init?(screen: NSScreen, bitmap: ShotBitmap) {
        guard let uuid = ScreenIdentity.uuid(for: screen) else { return nil }
        self.init(uuid: uuid, pixels: bitmap.size, points: bitmap.displaySize, scale: screen.backingScaleFactor)
    }
}
