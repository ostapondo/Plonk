import AppKit
import Carbon.HIToolbox

final class PinnedShotPanel: NSPanel {
    private enum Drag {
        case move(frame: CGRect, pointer: CGPoint)
        case resize(frame: CGRect, pointer: CGPoint, percent: Int)
    }

    let originalSize: CGSize
    private(set) var percent: Int
    var mode: ShotPinMode {
        didSet { positionControls() }
    }
    var onClose: (() -> Void)?
    var onUnpin: (() -> Void)?
    var makeMenu: (() -> NSMenu?)?
    private var drag: Drag?
    private var scroll = PinnedShotZoom()
    private var lastScrollTime: TimeInterval?
    private var pinch = PinnedShotZoom()
    private var pinchAnchor: (point: CGPoint, position: PinnedShotGeometry.Anchor)?
    private var rowPanel: NSPanel?

    private let surface: PinnedShotSurface
    private lazy var controls = PinnedShotControls(close: { [weak self] in self?.onClose?() },
                                                   unpin: { [weak self] in self?.onUnpin?() }) {
        [weak self] event in self?.dragPreview(event, resize: true)
    }

    init(placement: PinnedShotGeometry.Placement, originalSize: CGSize, mode: ShotPinMode) {
        self.originalSize = originalSize
        self.mode = mode
        percent = placement.percent
        surface = PinnedShotSurface(size: placement.frame.size)
        super.init(contentRect: placement.frame, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isFloatingPanel = true
        level = .floating
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isMovable = false
        collectionBehavior = [.fullScreenAuxiliary]
        animationBehavior = .none
        contentView = surface
        surface.addSubview(controls)
        surface.onDrag = { [weak self] event in self?.dragPreview(event, resize: false) }
        surface.onMagnify = { [weak self] event in self?.magnifyPreview(event) }
        for view in [surface, controls] {
            view.onPointerChanged = { [weak self] in self?.refreshHover() }
            view.onScroll = { [weak self] event in self?.zoom(with: event) }
            view.makeMenu = { [weak self] in self?.makeMenu?() }
        }
        positionControls()
    }

    override var canBecomeKey: Bool { true }

    override func performClose(_ sender: Any?) { onClose?() }

    override func close() {
        restoreControlsToSurface()
        super.close()
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .rightMouseDown, let menu = makeMenu?() {
            NSMenu.popUpContextMenu(menu, with: event, for: surface)
            refreshHover()
            return
        }
        super.sendEvent(event)
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == kVK_Escape { return }
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        if flags == .command, event.charactersIgnoringModifiers?.lowercased() == "w" {
            performClose(nil)
        } else if mode == .still, ShotKeyCommand(keyCode: Int(event.keyCode),
                     characters: event.charactersIgnoringModifiers, flags: flags, repeating: event.isARepeat) == .pin {
            onUnpin?()
        } else {
            super.keyDown(with: event)
        }
    }

    func display(_ image: CGImage) { surface.image = image }

    func show() {
        display()
        orderFrontRegardless()
        positionControls()
    }

    private var workArea: CGRect? {
        (screen ?? ScreenIdentity.screen(at: CGPoint(x: frame.midX, y: frame.midY)))?.visibleFrame
    }

    private var geometry: PinnedShotGeometry? {
        workArea.map { PinnedShotGeometry(originalSize: originalSize, workArea: $0) }
    }

    func zoomToPreset(_ percent: Int) {
        setZoom(percent, at: CGPoint(x: frame.midX, y: frame.midY), anchor: .center)
    }

    private func setZoom(_ percent: Int, at point: CGPoint, anchor: PinnedShotGeometry.Anchor) {
        guard let geometry else { return }
        let placement = geometry.place(percent, at: point, anchor: anchor)
        guard placement.percent != self.percent || placement.frame != frame else { return }
        self.percent = placement.percent
        setFrame(placement.frame, display: true)
        positionControls()
    }

    private func zoom(with event: NSEvent) {
        guard drag == nil, pinchAnchor == nil, event.momentumPhase.isEmpty else { return }
        let pointer = event.window?.convertPoint(toScreen: event.locationInWindow) ?? NSEvent.mouseLocation
        guard NSMouseInRect(pointer, frame, false) else { return }
        // Zoom follows the wheel direction independently of the document scrolling preference.
        let delta = event.isDirectionInvertedFromDevice ? -event.scrollingDeltaY : event.scrollingDeltaY
        if event.hasPreciseScrollingDeltas {
            guard let geometry else { return }
            if event.phase.contains(.began) || lastScrollTime.map({ event.timestamp - $0 > 0.3 }) != false {
                scroll = PinnedShotZoom()
            }
            lastScrollTime = event.timestamp
            let target = scroll.apply(delta, at: percent, limits: geometry.limits)
            if target != percent { setZoom(target, at: pointer, anchor: .init(pointer: pointer, in: frame)) }
            if !event.phase.intersection([.ended, .cancelled]).isEmpty { lastScrollTime = nil }
        } else if delta != 0 {
            scroll = PinnedShotZoom()
            let steps = max(1, Int(abs(delta).rounded()))
            let target = percent + (delta > 0 ? steps : -steps) * 10
            setZoom(target, at: pointer, anchor: .init(pointer: pointer, in: frame))
        }
    }

    private func magnifyPreview(_ event: NSEvent) {
        // AppKit delivers the whole gesture to the view under the pointer at .began.
        if !event.phase.intersection([.ended, .cancelled]).isEmpty {
            pinchAnchor = nil
            return
        }
        defer { if event.phase.isEmpty { pinchAnchor = nil } }
        guard drag == nil, let geometry else { return }
        if event.phase.contains(.began) || pinchAnchor == nil {
            let point = event.window?.convertPoint(toScreen: event.locationInWindow) ?? NSEvent.mouseLocation
            guard NSMouseInRect(point, frame, false) else { return }
            pinch = PinnedShotZoom()
            pinchAnchor = (point, .init(pointer: point, in: frame))
        }
        guard let pinchAnchor else { return }
        let target = pinch.apply(event.magnification * 100, at: percent, limits: geometry.limits)
        if target != percent { setZoom(target, at: pinchAnchor.point, anchor: pinchAnchor.position) }
    }

    private func dragPreview(_ event: NSEvent, resize: Bool) {
        let pointer = NSEvent.mouseLocation
        switch event.type {
        case .leftMouseDown:
            makeKey()
            drag = resize ? .resize(frame: frame, pointer: pointer, percent: percent)
                : .move(frame: frame, pointer: pointer)
            pinchAnchor = nil
            scroll = PinnedShotZoom()
        case .leftMouseDragged:
            switch drag {
            case .move(let start, let anchor):
                setFrameOrigin(CGPoint(x: start.minX + pointer.x - anchor.x, y: start.minY + pointer.y - anchor.y))
                positionControls()
            case .resize(let start, let anchor, let initial):
                guard let geometry else { return }
                let delta = CGPoint(x: pointer.x - anchor.x, y: pointer.y - anchor.y)
                let target = geometry.resizePercent(from: initial, current: percent, draggedBy: delta)
                if target != percent {
                    setZoom(target, at: CGPoint(x: start.minX, y: start.maxY), anchor: .topLeft)
                }
            case nil: break
            }
        case .leftMouseUp:
            drag = nil
            positionControls()
        default: break
        }
    }

    private func positionControls() {
        let row = workArea.flatMap {
            PinnedShotGeometry.controlRow(around: frame, in: $0, size: PinnedShotControls.rowSize)
        }
        // Keep delivering the drag to the same handle even when crossing an edge.
        if case .resize = drag {
            if let rowPanel {
                let current = rowPanel.frame
                let y = current.midY > frame.midY ? frame.maxY : frame.minY - current.height
                rowPanel.setFrameOrigin(CGPoint(x: current.minX, y: y))
            }
        } else if let row, isVisible, PinnedShotGeometry.showsControls(size: frame.size) {
            moveControlsToRow(row)
        } else {
            restoreControlsToSurface()
        }
        let bounds = rowPanel?.contentView?.bounds ?? surface.bounds
        controls.arrange(in: bounds, detached: rowPanel != nil, mode: mode, percent: percent)
        refreshHover()
    }

    private func moveControlsToRow(_ row: CGRect) {
        if let rowPanel {
            rowPanel.setFrame(row, display: true)
            return
        }
        let panel = NSPanel(contentRect: row, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.isReleasedWhenClosed = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true
        panel.animationBehavior = .none
        controls.removeFromSuperview()
        panel.contentView = controls
        rowPanel = panel
        addChildWindow(panel, ordered: .above)
        panel.orderFront(nil)
    }

    private func restoreControlsToSurface() {
        guard let rowPanel else { return }
        self.rowPanel = nil
        removeChildWindow(rowPanel)
        rowPanel.contentView = nil
        rowPanel.close()
        surface.addSubview(controls)
    }

    private func refreshHover() {
        let mouse = NSEvent.mouseLocation
        let containsPointer = NSMouseInRect(mouse, frame, false)
            || rowPanel.map { !$0.ignoresMouseEvents && NSMouseInRect(mouse, $0.frame, false) } == true
        let shown = PinnedShotGeometry.showsControls(size: frame.size) && (drag != nil || containsPointer)
        controls.setShown(shown)
        rowPanel?.ignoresMouseEvents = !shown
    }
}
