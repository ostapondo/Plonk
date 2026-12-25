import Foundation

struct AnnotationTransaction {
    let original: Annotation
    var preview: Annotation

    init(_ mark: Annotation) {
        original = mark
        preview = mark
    }

    var hasChanges: Bool { preview != original }

    func commit(to history: inout AnnotationHistory) {
        guard hasChanges, preview.id == original.id, history.annotation(id: original.id) == original else { return }
        history.replace(preview)
    }
}
