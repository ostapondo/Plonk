import AppKit

@MainActor
struct QuickShotControls {
    let dimensions = QuickShotDimensions()
    let toolbar: QuickShotToolbar
    let hint: QuickShotTips?
    private let pinButton: QuickShotButton?
    private let stylePanel = QuickShotStylePanel()
    private let safeArea: CGRect

    init(
        fixed: Bool, safeArea: CGRect, pinMode: ShotPinMode?, allowsScrolling: Bool,
        perform: @escaping (QuickShotToolbar.Action) -> Void
    ) {
        toolbar = QuickShotToolbar(fixed: fixed, allowsScrolling: allowsScrolling, perform: perform)
        pinButton =
            fixed
            ? nil
            : pinMode.map { mode in
                let button = QuickShotButton(symbol: "pin.fill", title: mode.actionTitle) { perform(.output(.pin)) }
                button.setTemplateImage(
                    ShotIcons.pin, side: 24,
                    tint: NSColor(srgbRed: 228 / 255, green: 232 / 255, blue: 238 / 255, alpha: 1))
                button.wantsLayer = true
                button.layer?.backgroundColor =
                    NSColor(srgbRed: 59 / 255, green: 59 / 255, blue: 59 / 255, alpha: 1).cgColor
                button.layer?.cornerRadius = QuickShotLayout.pinButtonSide / 2
                button.layer?.borderWidth = 1
                button.layer?.borderColor = NSColor.black.withAlphaComponent(0.74).cgColor
                button.layer?.shadowOffset = CGSize(width: 0, height: -1)
                button.layer?.shadowRadius = 1.5
                button.layer?.shadowOpacity = 0.3
                button.isHidden = true
                return button
            }
        self.safeArea = safeArea
        dimensions.isHidden = fixed
        hint = fixed ? nil : QuickShotTips([])
        if let hint {
            let margin = QuickShotLayout.controlInset
            // The flipped canvas puts its bottom edge at maxY.
            hint.setFrameOrigin(CGPoint(x: safeArea.minX + margin, y: safeArea.maxY - margin - hint.frame.height))
        }
    }

    var views: [NSView] {
        let views: [NSView?] = [hint, pinButton, dimensions, toolbar, stylePanel]
        return views.compactMap { $0 }
    }

    func contains(_ point: CGPoint) -> Bool {
        (!toolbar.isHidden && toolbar.frame.contains(point))
            || (!dimensions.isHidden && dimensions.frame.contains(point))
            || (pinButton.map { !$0.isHidden && $0.frame.contains(point) } ?? false) || handlesStyleClick(at: point)
    }

    func handlesStyleClick(at point: CGPoint) -> Bool { stylePanel.contains(point) }

    func showRegion(_ visible: Bool) {
        toolbar.isHidden = !visible
        dimensions.isHidden = !visible
        pinButton?.isHidden = !visible
        if !visible { stylePanel.dismiss() }
    }

    func place(
        over selection: CGRect, on display: CGRect, annotation: ShotAnnotationState, marks: ShotMarkup,
        viewWidth: CGFloat
    ) {
        let position = QuickShotLayout.place(
            dimensions: dimensions.frame.size, toolbar: fittedToolbarSize(),
            selection: selection, area: safeArea)
        dimensions.frame = position.dimensions
        toolbar.frame = position.toolbar
        pinButton?.frame = QuickShotLayout.pinButton(
            beside: selection, on: display, area: safeArea,
            avoiding: [position.dimensions, position.toolbar])
        placeStylePanel(annotation, marks: marks, avoiding: selection, viewWidth: viewWidth)
    }

    func placeAroundWindow(_ frame: CGRect, annotation: ShotAnnotationState, marks: ShotMarkup) {
        toolbar.frame = QuickShotLayout.windowToolbar(fittedToolbarSize(), outside: frame, in: safeArea)
        placeStylePanel(annotation, marks: marks, avoiding: frame, viewWidth: frame.width)
    }

    func placeFixed(imageSize: CGSize, annotation: ShotAnnotationState, marks: ShotMarkup) -> CGRect {
        let position = QuickShotLayout.fixed(
            image: imageSize, toolbar: fittedToolbarSize(),
            reserve: QuickShotStyleControls.size.height, area: safeArea)
        toolbar.frame = position.toolbar
        placeStylePanel(annotation, marks: marks, avoiding: position.image, viewWidth: position.image.width)
        return position.image
    }

    private func fittedToolbarSize() -> CGSize {
        toolbar.fittedSize(availableWidth: safeArea.width - 2 * QuickShotLayout.controlInset)
    }

    private func placeStylePanel(
        _ annotation: ShotAnnotationState, marks: ShotMarkup, avoiding content: CGRect,
        viewWidth: CGFloat
    ) {
        guard !toolbar.isHidden, let kind = annotation.styleKind(for: marks.interaction),
            let anchor = toolbar.anchor(for: kind)
        else {
            return stylePanel.dismiss()
        }
        var obstacles = [content]
        if !dimensions.isHidden { obstacles.append(dimensions.frame) }
        if let pinButton, !pinButton.isHidden { obstacles.append(pinButton.frame) }
        stylePanel.show(
            kind, annotation: annotation, marks: marks, viewWidth: viewWidth, anchor: anchor, toolbar: toolbar.frame,
            avoiding: obstacles, area: safeArea)
    }
}
