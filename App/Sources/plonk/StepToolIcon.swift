import SwiftUI

struct StepToolIcon: View {
    let number: Int

    var body: some View {
        Canvas { context, size in
            let diameter = min(size.width, size.height) - 2
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let circle = CGRect(x: center.x - diameter / 2, y: center.y - diameter / 2,
                                width: diameter, height: diameter)
            let scale = (diameter - 4) / (StepBadge.badgeWidth(for: number) - 5)
            let badge = StepBadge(number: number, color: .white, center: center, scale: scale)
            context.stroke(Path(ellipseIn: circle), with: .foreground, lineWidth: 1.25)
            badge.drawNumber(in: context, ink: .primary)
        }
        .frame(width: 28, height: 19)
        .accessibilityHidden(true)
    }

    @MainActor
    func templateImage() -> NSImage? {
        let renderer = ImageRenderer(content: self.environment(\.colorScheme, .light))
        renderer.scale = 2
        let image = renderer.nsImage
        image?.isTemplate = true
        return image
    }
}
