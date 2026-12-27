import SwiftUI

final class QuickShotStylePanel: NSView {
    private var host: NSHostingView<Content>?
    private var placement: QuickShotLayout.StylePlacement?

    override var isFlipped: Bool { true }

    func show(
        _ kind: Annotation.Kind, annotation: ShotAnnotationState, marks: ShotMarkup, viewWidth: CGFloat,
        anchor: CGRect, toolbar: CGRect, avoiding obstacles: [CGRect], area: CGRect
    ) {
        let position = QuickShotLayout.stylePanel(
            size: QuickShotStyleControls.size(for: kind),
            help: CGSize(width: QuickShotStyleControls.helpWidth, height: QuickShotStyleControls.helpHeight),
            anchor: anchor, toolbar: toolbar, avoiding: obstacles, area: area
        )
        guard position != placement || host?.rootView.kind != kind || host?.rootView.viewWidth != viewWidth else {
            return
        }
        placement = position
        frame = position.panel.union(position.help).insetBy(dx: -8, dy: -8)
        let content = Content(
            kind: kind, annotation: annotation, marks: marks, viewWidth: viewWidth,
            position: position, frame: frame)
        if let host {
            host.rootView = content
            host.frame = bounds
        } else {
            let host = NSHostingView(rootView: content)
            host.sizingOptions = []
            host.frame = bounds
            addSubview(host)
            self.host = host
        }
        window?.invalidateCursorRects(for: self)
    }

    func dismiss() {
        guard let host else { return }
        host.removeFromSuperview()
        self.host = nil
        placement = nil
        window?.invalidateCursorRects(for: self)
    }

    func contains(_ point: CGPoint) -> Bool {
        placement?.panel.contains(point) == true
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard contains(point) else { return nil }
        return super.hitTest(point) ?? self
    }

    override func mouseDown(with event: NSEvent) {}

    override func resetCursorRects() {
        if let placement {
            addCursorRect(placement.panel.offsetBy(dx: -frame.minX, dy: -frame.minY), cursor: .arrow)
        }
    }

    private struct Content: View {
        let kind: Annotation.Kind
        let annotation: ShotAnnotationState
        let marks: ShotMarkup
        let viewWidth: CGFloat
        let position: QuickShotLayout.StylePlacement
        let frame: CGRect

        var body: some View {
            Controls(
                kind: kind, annotation: annotation, marks: marks, viewWidth: viewWidth,
                position: position, origin: frame.origin
            )
            .id(kind)
            .frame(width: frame.width, height: frame.height)
        }
    }

    private struct Controls: View {
        let kind: Annotation.Kind
        let annotation: ShotAnnotationState
        let marks: ShotMarkup
        let viewWidth: CGFloat
        let position: QuickShotLayout.StylePlacement
        let origin: CGPoint
        @State private var sizeHovered = false

        var body: some View {
            ZStack {
                QuickShotStyleControls(
                    kind: kind, annotation: annotation, marks: marks, viewWidth: viewWidth,
                    sizeHovered: $sizeHovered
                )
                .position(x: position.panel.midX - origin.x, y: position.panel.midY - origin.y)
                if sizeHovered {
                    QuickShotStyleControls.sizeHelp
                        .frame(maxWidth: position.help.width)
                        .position(x: position.help.midX - origin.x, y: position.help.midY - origin.y)
                }
            }
        }
    }
}
