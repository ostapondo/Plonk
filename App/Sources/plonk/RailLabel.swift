import SwiftUI

// The name beside an icon in the rail, up the moment the pointer or the
// keyboard is on it. The system tooltip takes a second and a half, which is too
// long when the icon is all there is.
//
// The row only says that it wants a label and where it is; `railLabels()` draws
// it, outside the rail's scroll view and over the page, so nothing clips it.

struct RailLabel {
    let title: String
    let detail: String?
    let row: Anchor<CGRect>
}

private struct RailLabelKey: PreferenceKey {
    static let defaultValue: RailLabel? = nil

    static func reduce(value: inout RailLabel?, nextValue: () -> RailLabel?) {
        value = value ?? nextValue()
    }
}

extension View {
    func railLabel(_ title: String, detail: String? = nil, shown: Bool) -> some View {
        anchorPreference(key: RailLabelKey.self, value: .bounds) {
            shown ? RailLabel(title: title, detail: detail, row: $0) : nil
        }
    }

    /// Draws whichever label is asked for. Goes on the whole sidebar.
    func railLabels() -> some View {
        overlayPreferenceValue(RailLabelKey.self) { label in
            GeometryReader { geo in
                if let label {
                    let row = geo[label.row]
                    RailLabelView(title: label.title, detail: label.detail)
                        .offset(x: row.maxX + 6, y: row.midY - RailLabelView.height / 2)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

private struct RailLabelView: View {
    static let height: CGFloat = 28
    let title: String
    let detail: String?

    var body: some View {
        HStack(spacing: 10) {
            Text(title).foregroundStyle(Ink.text)
            if let detail { Text(detail).muted() }
        }
        .font(.system(size: 12))
        .fixedSize()
        .padding(.horizontal, 10)
        .frame(height: Self.height)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Ink.float))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Ink.line))
        .shadow(color: .black.opacity(0.35), radius: 9, y: 6)
    }
}
