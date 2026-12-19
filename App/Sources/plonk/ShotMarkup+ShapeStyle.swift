import SwiftUI

extension ShotMarkup {
    func strokeStyle(_ kind: Annotation.Kind, in session: ShotAnnotationState, viewWidth: CGFloat,
                     pixelWidth: CGFloat? = nil) -> Binding<AnnotationStyle>? {
        guard let path = AnnotationStyles.path(for: kind) else { return nil }
        let width = AnnotationViewport.referenceWidth(for: kind, viewWidth: viewWidth,
                                                      pixelWidth: pixelWidth ?? mosaicSource?.viewport.width)
        return Binding(get: {
            if let mark = self.interaction.selectedMark, mark.kind == kind {
                return mark.strokeStyle(referenceWidth: width)
            }
            return session.styles[keyPath: path]
        }, set: { style in
            self.updateStroke(style, kind: kind, path: path, in: session, referenceWidth: width)
        })
    }

    private func updateStroke(_ style: AnnotationStyle, kind: Annotation.Kind,
                              path: WritableKeyPath<AnnotationStyles, AnnotationStyle>,
                              in session: ShotAnnotationState, referenceWidth: CGFloat) {
        let current = session.styles[keyPath: path]
        let next: AnnotationStyle
        if var mark = interaction.selectedMark, mark.kind == kind {
            let previous = mark.strokeStyle(referenceWidth: referenceWidth)
            guard style != previous else { return }
            if style.width != previous.width {
                if let original = interaction.sizeTransaction?.original,
                   original.strokeStyle(referenceWidth: referenceWidth).width == style.width {
                    mark.width = original.width
                } else {
                    mark.width = Double(style.width) / max(referenceWidth, 1)
                }
            }
            mark.colorIndex = style.color.index
            interaction.updateSelected(mark)
            next = current.applyingChanges(from: previous, to: style)
        } else {
            guard current != style else { return }
            next = style
            if kind == .regionHighlight {
                interaction.applyRegionHighlightStyle(style, pixelWidth: referenceWidth)
            }
        }
        if next != current { session.styles[keyPath: path] = next }
        markupChanged()
    }

    func mosaicSize(in session: ShotAnnotationState) -> Binding<Int> {
        Binding(get: {
            self.interaction.selectedMark?.mosaicBlockSize ?? session.styles.mosaicBlockSize
        }, set: { self.updateMosaicSize($0, in: session) })
    }

    private func updateMosaicSize(_ size: Int, in session: ShotAnnotationState) {
        if var mark = interaction.selectedMark, let patch = mark.mosaic {
            guard mark.mosaicBlockSize != size else { return }
            if let original = interaction.sizeTransaction?.original, original.mosaicBlockSize == size {
                interaction.updateSelected(original)
            } else {
                guard let resized = mosaicSource?.render(patch, blockSize: size) else { return }
                mark.mosaic = resized
                mark.mosaicBlockSize = size
                interaction.updateSelected(mark)
            }
        }
        if session.styles.mosaicBlockSize != size { session.styles.mosaicBlockSize = size }
        markupChanged()
    }

    func sizeEditingChanged(_ editing: Bool, kind: Annotation.Kind) {
        if editing {
            if interaction.selectedMark?.kind == kind { interaction.beginSizeEditing() }
        } else {
            interaction.finishSizeEditing()
            markupChanged()
        }
    }
}
