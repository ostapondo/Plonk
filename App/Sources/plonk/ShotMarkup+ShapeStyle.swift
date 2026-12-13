import SwiftUI

extension ShotMarkup {
    func strokeStyle(_ kind: Annotation.Kind, in session: ShotAnnotationState, viewWidth: CGFloat,
                     pixelWidth: CGFloat? = nil) -> Binding<AnnotationStyle>? {
        guard let path = AnnotationStyles.path(for: kind) else { return nil }
        let referenceWidth = kind == .regionHighlight ? pixelWidth ?? mosaicSource?.viewport.width ?? viewWidth : viewWidth
        return Binding(get: {
            if let mark = self.history.selectedMark, mark.kind == kind {
                return mark.strokeStyle(referenceWidth: referenceWidth)
            }
            return session.styles[keyPath: path]
        }, set: { style in
            var next = session.styles[keyPath: path]
            if let mark = self.history.selectedMark, mark.kind == kind {
                let previous = mark.strokeStyle(referenceWidth: referenceWidth)
                guard style != previous else { return }
                self.history.applySelectedShapeStyle(style, referenceWidth: referenceWidth)
                if style.color != previous.color { next.color = style.color }
                if style.width != previous.width { next.width = style.width }
            } else {
                guard next != style else { return }
                next = style
                if kind == .regionHighlight {
                    self.history.applyRegionHighlightStyle(style, pixelWidth: referenceWidth)
                }
            }
            if next != session.styles[keyPath: path] { session.styles[keyPath: path] = next }
            self.markupChanged()
        })
    }

    func mosaicSize(in session: ShotAnnotationState) -> Binding<Int> {
        Binding(get: {
            self.history.selectedMark?.mosaicBlockSize ?? session.styles.mosaicBlockSize
        }, set: { size in
            if let current = self.history.selectedMark?.mosaicBlockSize {
                guard current != size, let source = self.mosaicSource else { return }
                self.history.applySelectedMosaicSize(size, source: source)
                guard self.history.selectedMark?.mosaicBlockSize == size else { return }
            }
            if session.styles.mosaicBlockSize != size { session.styles.mosaicBlockSize = size }
            self.markupChanged()
        })
    }

    func sizeEditingChanged(_ editing: Bool, kind: Annotation.Kind) {
        if kind == .text {
            textSizeEditingChanged(editing)
        } else if editing {
            history.beginShapeSizeEditing()
        } else {
            history.finishShapeSizeEditing()
            markupChanged()
        }
    }
}
