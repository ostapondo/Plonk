import SwiftUI

struct StepToolIcon: View {
    private static let size: CGFloat = 24
    private static let inset: CGFloat = 2
    private static let original: NSImage? = {
        let image = Localization.bundle.url(forResource: "Number", withExtension: "svg", subdirectory: "icon")
            .flatMap(NSImage.init(contentsOf:))
        image?.isTemplate = true
        return image
    }()

    let number: Int

    var body: some View {
        Group {
            if number == 1, let original = Self.original {
                Image(nsImage: original)
                    .renderingMode(.template)
            } else {
                Canvas { context, size in
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    let circle = CGRect(origin: .zero, size: size).insetBy(dx: Self.inset, dy: Self.inset)
                    let scale = 16 / (StepBadge.badgeWidth(for: number) - 8)
                    let badge = StepBadge(number: number, color: .white, center: center, scale: scale)
                    context.drawLayer { layer in
                        layer.fill(Path(ellipseIn: circle), with: .foreground)
                        layer.blendMode = .destinationOut
                        badge.drawNumber(in: layer, ink: .black)
                    }
                }
            }
        }
        .frame(width: Self.size, height: Self.size)
        .accessibilityHidden(true)
    }

    @MainActor
    func templateImage() -> NSImage? {
        if number == 1, let original = Self.original { return original }
        let renderer = ImageRenderer(content: self.foregroundStyle(.black))
        renderer.scale = 2
        let image = renderer.nsImage
        image?.isTemplate = true
        return image
    }
}
