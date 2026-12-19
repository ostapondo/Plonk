import CoreGraphics

enum QuickShotLayout {
    static let controlInset: CGFloat = 12
    static let selectionToolbarGap: CGFloat = 12
    static let pinButtonSide: CGFloat = 32

    static func tooltip(size: CGSize, anchorX: CGFloat, toolbar: CGRect, area: CGRect) -> CGRect {
        let area = area.insetBy(dx: 4, dy: 4)
        let width = min(size.width, area.width)
        let x = (anchorX - width / 2).clamped(to: area.minX...area.maxX - width)
        let below = toolbar.minY - 6 - size.height
        let above = toolbar.maxY + 6
        let y = (below >= area.minY ? below : above)
            .clamped(to: area.minY...max(area.minY, area.maxY - size.height))
        return CGRect(x: x, y: y, width: width, height: size.height)
    }

    struct MagnifierPlacement {
        let frame: CGRect
        let drawingOffset: CGPoint
    }

    // `details` is measured from the uncropped magnifier's top-left.
    static func magnifier(size: CGSize, details: CGRect, near pointer: CGPoint, area: CGRect,
                          avoiding obstacle: CGRect?) -> MagnifierPlacement? {
        let gap: CGFloat = 10
        let left = pointer.x - gap - size.width
        let right = pointer.x + gap
        let above = pointer.y - gap - size.height
        let below = pointer.y + gap
        let origins = [(left, above), (right, above), (right, below), (left, below)]
        let candidates: [(full: CGRect, visible: CGRect)] = origins.compactMap { x, y in
            let full = CGRect(origin: CGPoint(x: x, y: y), size: size)
            let visible = full.intersection(area)
            return visible.isEmpty ? nil : (full, visible)
        }
        let safeArea = area.insetBy(dx: 5, dy: 5)

        func surface(_ rect: CGRect) -> CGFloat { rect.isEmpty ? 0 : rect.width * rect.height }
        func priority(_ candidate: (full: CGRect, visible: CGRect)) -> (Int, CGFloat, CGFloat) {
            let overlap = obstacle.map { surface($0.intersection(candidate.visible)) } ?? 0
            let safe = safeArea.contains(candidate.full)
            if safe && overlap == 0 { return (3, 0, 0) }
            if area.contains(candidate.full) { return (2, -overlap, safe ? 1 : 0) }

            let translatedDetails = details.offsetBy(dx: candidate.full.minX, dy: candidate.full.minY)
            let showsDetails = candidate.visible.contains(translatedDetails)
            return (showsDetails ? 1 : 0, surface(candidate.visible), -overlap)
        }

        guard let best = candidates.max(by: { priority($0) < priority($1) }) else { return nil }
        // Keep the original drawing origin when the visible frame is cropped.
        return MagnifierPlacement(frame: best.visible,
                                  drawingOffset: CGPoint(x: best.full.minX - best.visible.minX,
                                                         y: best.full.minY - best.visible.minY))
    }

    struct StylePlacement: Equatable {
        let panel: CGRect
        let help: CGRect
        let above: Bool
        var beside = false
    }

    /// The panel goes under the toolbar, over it, then level with it on either side, taking
    /// the first spot that stays on screen and off every obstacle: the selection is where
    /// marks start, so a panel over it would swallow the clicks.
    static func stylePanel(size: CGSize, help: CGSize, anchor: CGRect, toolbar: CGRect,
                           avoiding obstacles: [CGRect], area: CGRect) -> StylePlacement {
        let area = area.insetBy(dx: 5, dy: 5)
        let gap: CGFloat = 12
        func fittingX(_ x: CGFloat, width: CGFloat) -> CGFloat {
            x.clamped(to: area.minX...max(area.minX, area.maxX - width))
        }
        let x = (anchor.midX - size.width / 2)
            .clamped(to: toolbar.minX...max(toolbar.minX, toolbar.maxX - size.width))
        let below = CGRect(x: fittingX(x, width: size.width), y: toolbar.maxY + gap,
                           width: size.width, height: size.height)
        let above = below.offsetBy(dx: 0, dy: toolbar.minY - gap - size.height - below.minY)
        let besideY = toolbar.midY - size.height / 2
        let right = CGRect(x: toolbar.maxX + gap, y: besideY, width: size.width, height: size.height)
        let left = right.offsetBy(dx: toolbar.minX - gap - size.width - right.minX, dy: 0)
        func onScreen(_ rect: CGRect) -> Bool {
            rect.minX >= area.minX && rect.maxX <= area.maxX && rect.minY >= area.minY && rect.maxY <= area.maxY
        }
        func clear(_ rect: CGRect) -> Bool { onScreen(rect) && !obstacles.contains { $0.intersects(rect) } }
        func overlap(_ rect: CGRect) -> CGFloat {
            obstacles.reduce(0) { total, obstacle in
                let shared = obstacle.intersection(rect)
                return total + (shared.isNull ? 0 : shared.width * shared.height)
            }
        }
        let candidates = [below, above, right, left]
        // With a selection nearly the height of the screen every spot touches it; then the
        // panel takes the one that covers least of it.
        let panel = candidates.first(where: clear)
            ?? candidates.filter(onScreen).min { overlap($0) < overlap($1) }
            ?? (below.maxY > area.maxY && above.minY >= area.minY ? above : below)
        let useAbove = panel == above
        let beside = panel == right || panel == left
        let helpWidth = min(help.width, area.width)
        let helpBelow = panel.maxY + 3
        let helpAbove = panel.minY - help.height - 3
        let preferredY = useAbove ? helpAbove : helpBelow
        let alternateY = useAbove ? helpBelow : helpAbove
        let helpY = (preferredY >= area.minY && preferredY + help.height <= area.maxY ? preferredY : alternateY)
            .clamped(to: area.minY...max(area.minY, area.maxY - help.height))
        return StylePlacement(panel: panel,
                              help: CGRect(x: fittingX(panel.midX - helpWidth / 2, width: helpWidth),
                                           y: helpY, width: helpWidth, height: help.height),
                              above: useAbove, beside: beside)
    }

    static func toolbar(dividers: [Bool], availableWidth: CGFloat, secondary: Bool = false)
        -> (size: CGSize, frames: [CGRect]) {
        let inset: CGFloat = secondary ? 8 : 7
        let padding: CGFloat = secondary ? 6 : 5
        let buttonWidth: CGFloat = secondary ? 36 : (availableWidth <= 620 ? 30 : 34)
        let buttonHeight: CGFloat = 32
        let gap: CGFloat = secondary ? 0 : 3
        let limit = max(availableWidth - inset, buttonWidth + inset)
        var x = inset
        var y = padding
        var right = inset
        let frames = dividers.map { divider in
            let width: CGFloat = divider ? 9 : buttonWidth
            if x > inset, x + width > limit {
                x = inset
                y += buttonHeight + gap
            }
            let frame = CGRect(x: x, y: y, width: width, height: buttonHeight)
            right = max(right, frame.maxX)
            x = frame.maxX + gap
            return frame
        }
        return (CGSize(width: right + inset, height: y + buttonHeight + padding), frames)
    }

    static func windowToolbar(_ size: CGSize, outside frame: CGRect, in area: CGRect) -> CGRect {
        let area = area.insetBy(dx: controlInset, dy: controlInset)
        let bar = regionToolbar(size, outside: frame, in: area, trailing: false)
        guard bar.intersects(frame) else { return bar }
        let above = CGRect(x: bar.minX, y: frame.minY - selectionToolbarGap - size.height,
                           width: size.width, height: size.height)
        return area.contains(above) ? above : bar
    }

    static func fixed(image: CGSize, toolbar: CGSize, reserve: CGFloat = 0,
                      area: CGRect) -> (image: CGRect, toolbar: CGRect) {
        let area = area.insetBy(dx: controlInset, dy: controlInset)
        let gap: CGFloat = 12
        let panelSpace = reserve > 0 ? gap + reserve : 0
        let bar = bottomToolbar(toolbar, in: area).offsetBy(dx: 0, dy: -panelSpace)
        let previewHeight = max(1, bar.minY - gap - area.minY)
        let scale = min(1, area.width / image.width, previewHeight / image.height)
        let size = CGSize(width: image.width * scale, height: image.height * scale)
        let top = area.minY + (previewHeight - size.height) / 2
        return (CGRect(x: area.midX - size.width / 2, y: top, width: size.width, height: size.height), bar)
    }

    static func place(dimensions: CGSize, toolbar: CGSize, selection: CGRect, area: CGRect, trailingToolbar: Bool = false)
        -> (dimensions: CGRect, toolbar: CGRect) {
        let area = area.insetBy(dx: controlInset, dy: controlInset)
        let bar = regionToolbar(toolbar, outside: selection, in: area, trailing: trailingToolbar)
        let xLimit = area.minX...max(area.minX, area.maxX - dimensions.width)
        let x = selection.minX.clamped(to: xLimit)
        let dimensionsGap: CGFloat = trailingToolbar ? 4 : 10
        let below = max(area.minY, selection.maxY + dimensionsGap)
        let candidates = [selection.minY - dimensionsGap - dimensions.height,
                          below, max(below, bar.maxY + 8), bar.minY - 8 - dimensions.height]
        for y in candidates {
            let label = CGRect(origin: CGPoint(x: x, y: y), size: dimensions)
            if area.contains(label), !label.intersects(selection), !label.intersects(bar) {
                return (label, bar)
            }
        }

        // An interactive badge inside the selection must leave its top handles reachable.
        let inset = trailingToolbar ? 0 : ShotSelection.handleLength
        let label = CGRect(x: (selection.minX + inset).clamped(to: xLimit),
                           y: max(selection.minY, area.minY) + inset,
                           width: dimensions.width, height: dimensions.height)
        return (label, bar)
    }

    static func pinButton(beside selection: CGRect, on display: CGRect, area: CGRect,
                          avoiding obstacles: [CGRect]) -> CGRect {
        let side = pinButtonSide
        let edgeGap: CGFloat = 8
        if selection == display {
            return CGRect(x: display.maxX - edgeGap - side, y: display.minY + edgeGap, width: side, height: side)
        }

        let area = area.insetBy(dx: controlInset, dy: controlInset)
        let cornerOutset: CGFloat = 4
        let gap = cornerOutset + edgeGap
        let yLimit = area.minY...max(area.minY, area.maxY - side)
        let xLimit = area.minX...max(area.minX, area.maxX - side)
        let top = (selection.minY - cornerOutset).clamped(to: yLimit)
        let trailing = (selection.maxX - gap - side).clamped(to: xLimit)
        let right = CGRect(x: selection.maxX + gap, y: top, width: side, height: side)
        let leftTop = selection.minY.clamped(to: display.minY...max(display.minY, display.maxY - side))
        let left = CGRect(x: selection.minX - edgeGap - side, y: leftTop, width: side, height: side)
        let above = CGRect(x: trailing, y: selection.minY - gap - side, width: side, height: side)
        let inside = CGRect(x: trailing, y: (selection.minY + gap).clamped(to: yLimit), width: side, height: side)
        func fits(_ frame: CGRect, in bounds: CGRect) -> Bool {
            bounds.contains(frame) && !obstacles.contains { $0.intersects(frame) }
        }
        if fits(right, in: area) { return right }
        if fits(left, in: display) { return left }
        return fits(above, in: area) ? above : inside
    }

    private static func regionToolbar(_ size: CGSize, outside selection: CGRect, in area: CGRect, trailing: Bool) -> CGRect {
        let gap = trailing ? 8 : selectionToolbarGap
        let lowestY = area.maxY - size.height
        let below = selection.maxY + gap
        let preferred = trailing ? selection.maxX - size.width : selection.midX - size.width / 2
        let alignedX = preferred.clamped(to: area.minX...max(area.minX, area.maxX - size.width))
        if below >= area.minY, below <= lowestY {
            return CGRect(origin: CGPoint(x: alignedX, y: below), size: size)
        }

        let left = selection.minX - area.minX
        let right = area.maxX - selection.maxX
        guard max(left, right) >= size.width + gap, lowestY >= area.minY else {
            return bottomToolbar(size, in: area)
        }
        let x = left >= right ? selection.minX - gap - size.width : selection.maxX + gap
        let y = (selection.maxY - size.height).clamped(to: area.minY...lowestY)
        return CGRect(origin: CGPoint(x: x, y: y), size: size)
    }

    private static func bottomToolbar(_ size: CGSize, in area: CGRect) -> CGRect {
        CGRect(origin: CGPoint(x: area.midX - size.width / 2, y: area.maxY - size.height), size: size)
    }
}
