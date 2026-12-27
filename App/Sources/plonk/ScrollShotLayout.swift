import CoreGraphics

enum ScrollShotLayout {
    static func preview(image: CGSize, selection: CGRect, area: CGRect, avoiding toolbar: CGRect = .null) -> CGRect {
        let gap: CGFloat = 12
        let width: CGFloat = 156
        let bottom = min(selection.maxY, area.maxY)
        if bottom > area.minY {
            let size = fit(image, width: width, height: bottom - area.minY)
            let top = max(area.minY, bottom - size.height)
            let right = CGRect(x: selection.maxX + gap, y: top, width: size.width, height: size.height)
            let left = CGRect(
                x: selection.minX - gap - size.width, y: right.minY, width: size.width, height: size.height)
            if let side = [right, left].first(where: {
                $0.minX >= area.minX && $0.maxX <= area.maxX && !$0.intersects(toolbar)
            }) {
                return side
            }
        }

        let visible = selection.intersection(area)
        guard !visible.isEmpty else { return .zero }
        let inset = visible.insetBy(dx: min(gap, visible.width / 4), dy: min(gap, visible.height / 4))
        let insetBottom = toolbar.intersects(inset) ? min(inset.maxY, toolbar.minY - gap) : inset.maxY
        guard inset.width > 0, insetBottom > inset.minY else { return .zero }
        let size = fit(image, width: min(144, inset.width * 0.5), height: insetBottom - inset.minY)
        return CGRect(
            x: inset.maxX - size.width, y: insetBottom - size.height,
            width: size.width, height: size.height)
    }

    private static func fit(_ image: CGSize, width: CGFloat, height: CGFloat) -> CGSize {
        let scale = min(width / image.width, height / image.height)
        return CGSize(width: image.width * scale, height: image.height * scale)
    }
}
