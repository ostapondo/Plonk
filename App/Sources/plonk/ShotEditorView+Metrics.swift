import SwiftUI

extension ShotEditorView {
    static let minimumSize = CGSize(width: 780, height: 520)
    static let titleHeight: CGFloat = 32
    static let toolbarHeight: CGFloat = 48
    static let footerHeight: CGFloat = 40
    static let sideInset: CGFloat = 16
    static let canvasInset: CGFloat = 40

    static func initialSize(for image: CGSize) -> CGSize {
        CGSize(
            width: (image.width + 2 * sideInset).clamped(to: 800...1400),
            height: (image.height + titleHeight + toolbarHeight + footerHeight + 2 * canvasInset).clamped(to: 600...900)
        )
    }
}
