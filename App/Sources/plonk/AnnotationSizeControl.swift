import SwiftUI

struct AnnotationSizeControl: View {
    static let size = CGSize(width: 37, height: 33)

    @Binding var value: Int
    let kind: Annotation.Kind
    @Binding var hovering: Bool
    var onEditingChanged: (Bool) -> Void = { _ in }
    @Environment(\.displayScale) private var displayScale
    @GestureState private var isDragging = false
    @State private var dragValues: (start: Int, last: Int)?

    private let diameter: CGFloat = 25
    private let rim: CGFloat = 1
    private let surface = Color(white: 0.23)
    private let ink = Color(white: 0.94)

    var body: some View {
        let size = kind.sizeControl
        let valueLabel = size.valueLabel(value)
        ZStack(alignment: .topLeading) {
            dial
                .frame(width: diameter, height: diameter)
                .contentShape(Circle())
                .onContinuousHover { phase in
                    guard dragValues == nil else { return }
                    switch phase {
                    case .active(let location): updateHover(at: location)
                    case .ended: hovering = false
                    }
                }
                .gesture(drag)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(size.title))
                .accessibilityValue(Text(valueLabel))
                .accessibilityHint(Text(.annotationSizeDragHelp))
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: value = min(value + 1, size.range.upperBound)
                    case .decrement: value = max(value - 1, size.range.lowerBound)
                    @unknown default: break
                    }
                }
                .offset(x: 6, y: 4)

            if hovering {
                directions
            }
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        .overlay(alignment: .topLeading) {
            if hovering || dragValues != nil {
                Text(valueLabel)
                    .font(.system(size: 9, weight: .semibold).monospacedDigit())
                    .foregroundStyle(ink)
                    .fixedSize()
                    .frame(width: kind == .mosaic ? Self.size.width : 53, alignment: .trailing)
                    .offset(y: 27)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .onChange(of: isDragging) { if !$0 { finishDrag() } }
    }

    private var dial: some View {
        let pixel = 1 / displayScale
        let dotValue = kind == .stepNumber ? 4 * CGFloat(value) / CGFloat(AnnotationStep.defaultDiameter) : CGFloat(value)
        let fill = (6 + 0.65 * (dotValue - 1)).rounded()
        let dotInset = max((diameter - fill) / 2, rim + pixel)
        return AnnotationCircle(fill: ink, fillInset: dotInset, background: surface,
                                strokes: [.init(color: ink.opacity(0.68), width: rim)])
    }

    private var directions: some View {
        Path { path in
            let center = CGPoint(x: 6 + diameter / 2, y: 4 + diameter / 2)
            let distance: CGFloat = diameter / 2 + 2
            for (x, y) in [(CGFloat(0), CGFloat(-1)), (1, 0), (0, 1), (-1, 0)] {
                let tip = CGPoint(x: center.x + x * distance, y: center.y + y * distance)
                let base = CGPoint(x: tip.x - 2 * x, y: tip.y - 2 * y)
                path.move(to: CGPoint(x: base.x - 2 * y, y: base.y + 2 * x))
                path.addLine(to: tip)
                path.addLine(to: CGPoint(x: base.x + 2 * y, y: base.y - 2 * x))
            }
        }
        .stroke(ink, lineWidth: 1)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isDragging) { _, active, _ in active = true }
            .onChanged(updateDrag)
            .onEnded { value in
                guard dragValues != nil else { return }
                updateDrag(value)
                finishDrag()
            }
    }

    private func updateDrag(_ drag: DragGesture.Value) {
        let previous = dragValues ?? (start: value, last: value)
        let next = AnnotationStyle.draggedWidth(from: previous.start, horizontal: drag.translation.width,
                                               vertical: drag.translation.height, in: kind.widthRange)
        let started = dragValues == nil
        dragValues = (start: previous.start, last: next)
        if started { onEditingChanged(true) }
        if next != previous.last { value = next }
        updateHover(at: drag.location)
    }

    private func finishDrag() {
        guard dragValues != nil else { return }
        dragValues = nil
        onEditingChanged(false)
    }

    private func updateHover(at location: CGPoint) {
        let radius = diameter / 2
        hovering = hypot(location.x - radius, location.y - radius) <= radius
    }
}
