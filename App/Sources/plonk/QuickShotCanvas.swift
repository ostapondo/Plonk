import AppKit
import Combine

final class QuickShotCanvas: NSView {
    let bitmap: ShotBitmap
    let mosaicSource: ShotMosaicSource
    let annotation: ShotAnnotationState
    private let safeArea: CGRect
    let previewFrame: CGRect?
    private let allowsRegion: Bool
    var fixed: Bool { previewFrame != nil }
    let pinMode: ShotPinMode?
    let markup: QuickShotMarkupView
    let marks = ShotMarkup()
    var selection: CGRect?
    var aspectRatio: CGFloat?
    private var gesture: QuickShotGesture?
    private var pointerArea: NSTrackingArea?
    lazy var controls = QuickShotControls(fixed: fixed, safeArea: safeArea, pinMode: pinMode) {
        [weak self] in self?.perform($0)
    }
    private var accentObservation: AnyCancellable?
    private var highlightStyleObservation: AnyCancellable?
    var onCancel: (() -> Void)?
    var onSelect: (() -> Void)?
    var marksAnywhere: (() -> Bool)?
    var onSelectDisplay: ((Bool) -> Void)?
    var onDragStateChange: (() -> Void)?
    var windowTarget: ((CGPoint) -> ShotWindowTargets.Target?)?
    var onWindowClick: ((CGWindowID?, Bool, Bool) -> Void)?
    var windowOutlines = QuickShotBackdrop(selection: nil) {
        didSet { if oldValue != windowOutlines { refresh() } }
    }
    var onOutput: ((QuickShotOutput, ShotCrop) -> Void)?

    init(bitmap: ShotBitmap, size: CGSize, safeArea: CGRect, previewFrame: CGRect? = nil,
         allowsRegion: Bool = true, model: AppModel = AppModel(),
         annotation: ShotAnnotationState? = nil, pinMode: ShotPinMode? = nil) {
        self.bitmap = bitmap
        mosaicSource = ShotMosaicSource(bitmap: bitmap)
        self.annotation = annotation ?? ShotAnnotationState(defaults: model.config.shotAnnotationStyles)
        self.safeArea = safeArea
        self.previewFrame = previewFrame
        self.allowsRegion = allowsRegion
        self.pinMode = pinMode
        let frame = CGRect(origin: .zero, size: size)
        markup = QuickShotMarkupView(frame: frame, image: bitmap.image, mosaicSource: mosaicSource)
        super.init(frame: frame)
        if fixed {
            markup.wantsLayer = true
            markup.layer?.borderWidth = 2
            markup.layer?.borderColor = QuickShotBackdrop.accent.cgColor
            selection = CGRect(origin: .zero, size: bitmap.size)
        }
        addSubview(markup)
        marks.input.canvas = self
        marks.input.onEscape = { [weak self] in self?.handle(.cancel) }
        addSubview(marks.input)
        marks.onTextChange = { [weak self] in self?.refresh() }
        controls.views.forEach { addSubview($0) }
        accentObservation = model.$config.map(\.appearance).removeDuplicates().sink { [weak self] appearance in
            self?.controls.toolbar.accent = appearance.accent
        }
        highlightStyleObservation = self.annotation.$styles.map(\.regionHighlight)
            .removeDuplicates().dropFirst().sink { [weak self] style in
                guard let self, self.annotation.tool == .regionHighlight else { return }
                marks.history.applyRegionHighlightStyle(style, pixelWidth: bitmap.size.width)
                refresh()
            }
        configureDimensions()
        refresh()
    }

    required init?(coder: NSCoder) { nil }
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    var hasMarks: Bool { marks.history.canUndo || marks.history.canRedo || marks.draft != nil }
    /// A region being drawn or resized, which only the canvas it started on samples.
    var isDraggingRegionBoundary: Bool { gesture?.isDraggingRegionBoundary == true }

    var geometry: ShotSelection { ShotSelection(pixels: bitmap.size, view: bounds.size) }
    var drawingRegion: ShotRegionGesture? { gesture?.drawingRegion }

    var hasSelection: Bool { selection != nil }
    var isTrackingPointer: Bool { gesture != nil }
    var isWaitingForSelection: Bool { !fixed && !hasSelection && drawingRegion == nil }
    var hint: QuickShotTips? { controls.hint }

    /// The region on screen in view points: the one being drawn, else the selection.
    var regionFrame: CGRect? {
        let region = if let draft = drawingRegion { geometry.selection(from: draft.start, to: draft.end) } else { selection }
        return region.map(geometry.viewRect)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let pointerArea { removeTrackingArea(pointerArea) }
        let area = NSTrackingArea(rect: .zero, options: [.activeAlways, .inVisibleRect, .mouseMoved, .mouseEnteredAndExited],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        pointerArea = area
    }

    override func mouseEntered(with event: NSEvent) { mouseMoved(with: event) }

    override func mouseMoved(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard !controls.contains(point) else { return }
        if fixed {
            let cursor = markup.frame.contains(point) && annotation.tool != nil ? markCursor : .arrow
            return cursor.set()
        }
        switch press(at: point) {
        case .mark: markCursor.set()
        case .adjust(let handle) where handle != .zero: QuickShotResizeCursor.forHandle(handle).set()
        case .adjust: NSCursor.openHand.set()
        default: NSCursor.crosshair.set()
        }
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard gesture == nil, !controls.contains(point) else { return }
        marks.finishText()
        if window?.isKeyWindow == false { window?.makeKey() }
        window?.makeFirstResponder(self)
        if event.clickCount >= 2, annotation.tool != .text, handleTextClick(at: point, count: event.clickCount) { return }
        if fixed {
            if markup.frame.contains(point) { beginMark(at: point, count: event.clickCount) }
            else { marks.deselectText() }
            return
        }
        switch press(at: point) {
        case .mark: beginMark(at: point, count: event.clickCount)
        case .adjust(let handle):
            marks.deselectText()
            guard let selection else { return }
            gesture = .adjust(from: geometry.pixelPoint(point), original: selection, handle: handle)
            if handle == .zero { NSCursor.closedHand.set() }
        case .select:
            let target = windowTarget?(point) ?? .desktop
            gesture = .create(ShotRegionGesture(start: point, target: target, allowsRegion: allowsRegion,
                                                extending: !hasSelection && onWindowClick != nil
                                                    && event.modifierFlags.contains(.shift)))
        case .ignore: marks.deselectText()
        }
    }

    private func beginMark(at point: CGPoint, count: Int) {
        if annotation.tool == .text, handleTextClick(at: point, count: count) { return }
        marks.deselectText()
        let start = ImageFit.unitPoint(point, in: markup.frame)
        guard annotation.beginMark(in: &marks.history, at: start, viewWidth: markup.frame.width,
                                   pixelWidth: bitmap.size.width) else { return }
        gesture = .mark(from: point, dragged: false)
    }

    override func mouseDragged(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        switch gesture {
        case .create(var region):
            let wasDragging = region.isDragging
            region.update(to: point)
            gesture = .create(region)
            if region.isDragging != wasDragging { onDragStateChange?() }
            guard region.isDragging else { return }
        case .adjust(let start, let original, let handle):
            let current = geometry.pixelPoint(point)
            let delta = CGPoint(x: current.x - start.x, y: current.y - start.y)
            selection = handle == .zero ? geometry.move(original, by: delta)
                : geometry.resize(original, handle: handle, by: delta, ratio: aspectRatio)
        case .mark(let start, let dragged):
            gesture = .mark(from: start, dragged: dragged || hypot(point.x - start.x, point.y - start.y) >= 1)
            marks.history.drag(to: ImageFit.unitPoint(point, in: markup.frame), constrainedIn: constraintSize(for: event))
        case nil: return
        }
        refresh()
    }

    override func mouseUp(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        switch gesture {
        case .create(var region):
            gesture = nil
            let target = windowTarget?(point) ?? (bounds.contains(point) ? .desktop : nil)
            let shift = event.modifierFlags.contains(.shift)
            switch region.finish(at: point, target: target) {
            case .region:
                if let rect = geometry.selection(from: region.start, to: region.end) { confirmSelection(rect) }
                else { onDragStateChange?() }
            case .window(let id): onWindowClick?(id, region.extending, shift)
            case .display: onSelectDisplay?(true)
            case .waiting: onWindowClick?(nil, region.extending, shift)
            }
        case .mark(let start, let dragged):
            if !dragged, hypot(point.x - start.x, point.y - start.y) < 1, handleTextClick(at: start, count: 1) {
                marks.history.cancel()
            } else {
                marks.history.end(at: ImageFit.unitPoint(point, in: markup.frame), constrainedIn: constraintSize(for: event),
                                  mosaicSource: mosaicSource, mosaicClip: selection)
            }
        case .adjust(let start, let original, let handle):
            if handle == .zero, selection == original, geometry.pixelPoint(point) == start,
               handleTextClick(at: point, count: 1) { break }
            mouseDragged(with: event)
        case nil: return
        }
        gesture = nil
        refresh()
        if window?.isVisible == true { mouseMoved(with: event) }
    }

    override func flagsChanged(with event: NSEvent) {
        if case .mark = gesture, marks.history.updateShiftConstraint(in: constraintSize(for: event)) { refresh() }
        super.flagsChanged(with: event)
    }

    private func constraintSize(for event: NSEvent) -> CGSize? {
        event.modifierFlags.contains(.shift) ? bitmap.size : nil
    }

    override func keyDown(with event: NSEvent) {
        if ShotKeyCommand(keyCode: Int(event.keyCode), characters: event.charactersIgnoringModifiers,
                          flags: event.modifierFlags, repeating: event.isARepeat) == .cancel {
            handle(.cancel)
        } else if !marks.deleteSelection(with: event) {
            super.keyDown(with: event)
        }
    }

    func handle(_ command: ShotKeyCommand) {
        if command == .selectDisplay { onSelectDisplay?(false); return }
        if command == .cancel, marks.draft != nil {
            if !marks.input.hasMarkedText { marks.finishText() }
            return
        }
        if let action = command.toolbarAction { perform(action) }
    }

    /// Replaces selection and marks with `rect` in pixels, or the whole display.
    func select(_ rect: CGRect? = nil) {
        let rect = rect ?? mosaicSource.viewport
        guard !fixed, allowsRegion, selection != rect else { return }
        confirmSelection(rect)
        refresh()
    }

    private func confirmSelection(_ rect: CGRect) {
        resetSelectionEditing(to: rect)
        onSelect?()
    }

    func clearSelection() {
        guard !fixed, selection != nil else { return }
        gesture = nil
        resetSelectionEditing(to: nil)
        refresh()
    }

    private func resetSelectionEditing(to rect: CGRect?) {
        selection = rect
        aspectRatio = nil
        marks.selectTool(nil, in: annotation)
        marks.history = AnnotationHistory()
    }

    private func perform(_ action: QuickShotToolbar.Action) {
        switch action {
        case .undo, .redo:
            marks.stepHistory(redo: action == .redo)
            marks.input.restoreFocus()
        case .tool(let choice):
            marks.history.finishHighlightStyleEditing()
            marks.selectTool(annotation.tool == choice ? nil : choice, in: annotation)
            if let window {
                if !window.isKeyWindow { window.makeKey() }
                window.makeFirstResponder(self)
            }
        case .cancel:
            guard marks.history.live?.kind == .mosaic else { onCancel?(); return }
            marks.history.cancel()
            gesture = nil
        case .output(let action):
            guard hasSelection, gesture == nil, action != .pin || pinMode != nil else { return }
            if action != .editor {
                marks.finishText()
                window?.makeFirstResponder(self)
            }
            guard let crop = selectedCrop else {
                HUD.shared.show(.shotEditorRenderFailed)
                return
            }
            onOutput?(action, crop)
            return
        }
        refresh()
    }
}
