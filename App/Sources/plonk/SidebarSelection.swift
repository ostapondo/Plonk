import SwiftUI

// The pill behind the open sidebar row. One view for the whole list, placed
// over whichever row reports itself selected, so a change of page slides the
// same pill instead of fading one out and another in.

struct SidebarSelectionKey: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
    }
}

struct SidebarSelectionPill: View {
    let anchor: Anchor<CGRect>?

    static let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)

    var body: some View {
        GeometryReader { geo in
            if let anchor {
                let rect = geo[anchor]
                Self.shape.fill(Ink.selected)
                    .frame(width: rect.width, height: rect.height)
                    .offset(x: rect.minX, y: rect.minY)
            }
        }
        .allowsHitTesting(false)
    }
}

extension View {
    /// Reports this row's bounds to the pill while it is the open one.
    func sidebarSelection(_ selected: Bool) -> some View {
        anchorPreference(key: SidebarSelectionKey.self, value: .bounds) { selected ? $0 : nil }
    }
}
