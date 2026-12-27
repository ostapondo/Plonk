import Foundation
import Testing

@testable import plonk

struct AnnotationInteractionTests {
    @Test func updatingOneStyleFieldPreservesTheOtherToolDefault() {
        let defaults = AnnotationStyle(width: 12, color: .blue)
        let selected = AnnotationStyle(width: 5, color: .red)
        let recolored = defaults.applyingChanges(from: selected, to: .init(width: 5, color: .green))
        let resized = defaults.applyingChanges(from: selected, to: .init(width: 7, color: .red))
        #expect(recolored == AnnotationStyle(width: 12, color: .green))
        #expect(resized == AnnotationStyle(width: 7, color: .blue))
    }

    private let rect = CGRect(x: 0, y: 0, width: 400, height: 200)

    @Test func canceledSizePreviewKeepsSelectionAndRedo() throws {
        var interaction = AnnotationInteraction()
        interaction.begin(.rectangle, at: .zero, color: 0, width: 0.01)
        interaction.end(at: CGPoint(x: 0.5, y: 0.5))
        let original = try #require(interaction.selectedMark)
        var changed = original
        changed.width = 0.02
        interaction.updateSelected(changed)
        interaction.undo()
        interaction.beginSizeEditing()
        interaction.updateSelected(changed)
        #expect(interaction.selectedMark == changed)
        #expect(interaction.annotations == [original])
        #expect(!interaction.canRedo)
        interaction.cancel()
        #expect(interaction.selectedMark == original)
        #expect(interaction.canRedo)
        interaction.redo()
        #expect(interaction.annotations == [changed])
    }

    @Test func stalePreviewCannotReplaceAnotherMarkOrOverwriteANewerChange() {
        var history = AnnotationHistory()
        let mark = Annotation(kind: .line, points: [.zero, CGPoint(x: 1, y: 1)], colorIndex: 0, width: 0.01)
        history.append(mark)
        var change = AnnotationTransaction(mark)
        change.preview.width = 0.02
        var newer = mark
        newer.colorIndex = 1
        history.replace(newer)
        change.commit(to: &history)
        #expect(history.annotations == [newer])
        history.remove(id: mark.id)
        let other = Annotation(kind: .arrow, points: mark.points, colorIndex: 1, width: 0.03)
        history.append(other)
        change.commit(to: &history)
        #expect(history.annotations == [other])
        history.undo()
        history.undo()
        #expect(history.annotations == [newer])
    }

    @MainActor @Test func textAndShapeShareOneSelection() throws {
        var interaction = AnnotationInteraction()
        interaction.begin(.rectangle, at: .zero, color: 0, width: 0.01)
        interaction.end(at: CGPoint(x: 0.5, y: 0.5))
        let rectangle = try #require(interaction.selectedMark)
        let text = Annotation.text(
            at: CGPoint(x: 0.75, y: 0.5), content: "Text", style: .init(), captureWidth: rect.width)
        interaction.commitText(text)
        let point = CGPoint(x: 302, y: 102)
        #expect(interaction.beginEdit(at: point, size: rect.size, viewport: rect, allowsText: true) == true)
        #expect(interaction.selectedID == text.id)
        interaction.cancel()
        #expect(interaction.beginEdit(at: CGPoint(x: 100, y: 0), size: rect.size, viewport: rect) == true)
        #expect(interaction.selectedID == rectangle.id)
        interaction.cancel()
        #expect(interaction.annotations == [rectangle, text])
    }

    @Test func viewportKeepsClippingSeparateFromTheCoordinateOrigin() {
        let image = CGRect(x: 20, y: 50, width: 400, height: 200)
        let pixels = CGRect(x: 30, y: 90, width: 800, height: 400)
        let viewport = AnnotationViewport(image: image, clip: image.insetBy(dx: 25, dy: 25), pixels: pixels)
        let center = CGPoint(x: 220, y: 150)
        #expect(viewport.localPoint(image.origin) == nil)
        #expect(viewport.localPoint(center) == CGPoint(x: 200, y: 100))
        #expect(viewport.unitPoint(center) == CGPoint(x: 0.5, y: 0.5))
        #expect(viewport.unitPoint(CGPoint(x: -80, y: 50)) == CGPoint(x: -0.25, y: 0))
        #expect(AnnotationViewport.pixelPoint(CGPoint(x: 0.5, y: 0.5), in: pixels) == CGPoint(x: 430, y: 290))
        #expect(viewport.viewRect(for: pixels) == image)
    }
}
