import CoreGraphics

struct ShotWindowSelection {
    private(set) var ids: Set<CGWindowID> = []
    private(set) var display: CGRect?

    func accepts(_ frame: CGRect) -> Bool { display == nil || display == frame }

    mutating func toggle(_ id: CGWindowID, on frame: CGRect) {
        guard accepts(frame) else { return }
        if !ids.insert(id).inserted { ids.remove(id) }
        display = ids.isEmpty ? nil : frame
    }

    mutating func take() -> Set<CGWindowID> {
        defer { self = Self() }
        return ids
    }
}
