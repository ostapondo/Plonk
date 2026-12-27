import SwiftUI

/// Tabs inside a page: words on a line, the open one underlined. The pages
/// under Capture, Agents and Settings get theirs from `PageShell`; use this
/// for tabs within one page.
///
///     TabBar(selection: $tab, options: [(.zonesBehavior, Tab.behavior), (.commonShortcuts, .shortcuts)])
struct TabBar<Tag: Hashable>: View {
    @Binding var selection: Tag
    let options: [(label: LocalizedStringResource, tag: Tag)]

    var body: some View {
        FlowLayout(spacing: 24) {
            ForEach(options, id: \.tag) { option in
                let open = selection == option.tag
                Button {
                    selection = option.tag
                } label: {
                    Text(option.label)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(open ? Ink.text : Ink.secondary)
                        .fixedSize()
                        .padding(.horizontal, 2)
                        .frame(height: 36)
                        .overlay(alignment: .bottom) {
                            Rectangle().fill(open ? Ink.text : .clear).frame(height: 2)
                        }
                        .contentShape([.interaction, .focusEffect], Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(open ? .isSelected : [])
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) { Hairline() }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
    }
}

/// The line between two rows.
struct Hairline: View {
    var body: some View {
        Rectangle().fill(Ink.hairline).frame(height: 1).accessibilityHidden(true)
    }
}
