import SwiftUI

/// The ruler at work on `RulerSample`, in the colour it draws with on screen.
/// Shrinks whole where the page is narrower than the bar.
struct RulerPreview: View {
    let measurement: RulerMeasurement
    let tint: Color

    private static let margin: CGFloat = 24

    var body: some View {
        Canvas { context, size in
            let bar = RulerSample.bar
            let scale = min(1, (size.width - Self.margin * 2) / bar.width)
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -bar.width / 2, y: -bar.height / 2)
            drawBar(in: context)
            drawRuns(in: context)
        }
        .frame(height: 200)
        .frame(maxWidth: .infinity)
        .well(radius: Ink.radius)
        .accessibilityElement()
        .accessibilityAddTraits(.isImage)
        .accessibilityLabel(Text(measurement.summary))
    }

    private func drawBar(in context: GraphicsContext) {
        let shape = Path(
            roundedRect: CGRect(origin: .zero, size: RulerSample.bar), cornerRadius: 4, style: .continuous)
        context.fill(shape, with: .color(Ink.selected))
        context.stroke(shape, with: .color(Ink.line), lineWidth: 1)
        for x in RulerSample.lines {
            context.fill(
                Path(CGRect(x: x, y: 0, width: 1, height: RulerSample.bar.height)), with: .color(Ink.hairline))
        }
    }

    private func drawRuns(in context: GraphicsContext) {
        let run = measurement.rect
        let pointer = RulerSample.pointer
        let tick: CGFloat = 9
        var path = Path()
        path.move(to: CGPoint(x: run.minX, y: pointer.y))
        path.addLine(to: CGPoint(x: run.maxX, y: pointer.y))
        path.move(to: CGPoint(x: pointer.x, y: run.minY))
        path.addLine(to: CGPoint(x: pointer.x, y: run.maxY))
        for x in [run.minX + 1, run.maxX - 1] {
            path.move(to: CGPoint(x: x, y: pointer.y - tick))
            path.addLine(to: CGPoint(x: x, y: pointer.y + tick))
        }
        for y in [run.minY + 1, run.maxY - 1] {
            path.move(to: CGPoint(x: pointer.x - tick, y: y))
            path.addLine(to: CGPoint(x: pointer.x + tick, y: y))
        }
        context.stroke(path, with: .color(tint), lineWidth: 2)

        drawLabel(
            measurement.horizontalLabel, at: CGPoint(x: run.minX + run.width / 4, y: pointer.y), in: context)
        drawLabel(measurement.verticalLabel, at: CGPoint(x: pointer.x + 42, y: run.maxY + 23), in: context)
    }

    private func drawLabel(_ text: String, at centre: CGPoint, in context: GraphicsContext) {
        let label = context.resolve(
            Text(text).font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundStyle(Ink.onProminent))
        let size = label.measure(in: CGSize(width: 200, height: 40))
        let chip = CGRect(
            x: centre.x - size.width / 2 - 8, y: centre.y - 11, width: size.width + 16, height: 22)
        context.fill(Path(roundedRect: chip, cornerRadius: 6, style: .continuous), with: .color(Ink.prominent))
        context.draw(label, at: centre)
    }
}
