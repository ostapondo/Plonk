import SwiftUI

/// A heading with an optional "?" beside it. `SettingsSection` draws its own;
/// use this over content that is not a list of rows.
struct SectionHead: View {
    let title: LocalizedStringResource
    var topics: [HelpTopic] = []

    init(title: LocalizedStringResource, help: LocalizedStringResource? = nil) {
        self.init(title: title, topics: help.map { [HelpTopic(text: $0)] } ?? [])
    }

    init(title: LocalizedStringResource, topics: [HelpTopic]) {
        self.title = title
        self.topics = topics
    }

    var body: some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .muted()
                .accessibilityAddTraits(.isHeader)
            HelpButton(subject: String(localized: title), topics: topics)
        }
        .frame(minHeight: 20)
    }
}

/// Rows under a heading, with a line between each two. Everything the rows
/// give as `detail` is gathered behind the heading's "?", after the section's
/// own `help`.
///
///     SettingsSection(title: .zonesDragging, help: .zonesDraggingHelp) {
///         ToggleRow(title: .zonesDragToSnap, detail: .zonesDragToSnapDetail, isOn: $on)
///     }
///
/// Without a title each row shows its own "?" and `help` goes unused.
struct SettingsSection<Content: View>: View {
    var title: LocalizedStringResource?
    var help: LocalizedStringResource?
    /// Said under the heading, always visible.
    var notice: Notice?
    @ViewBuilder var content: Content
    @State private var gathered: [HelpTopic] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title {
                SectionHead(title: title, topics: (help.map { [HelpTopic(text: $0)] } ?? []) + gathered)
                    .padding(.bottom, 4)
            }
            if let notice { NoticeText(notice).padding(.bottom, 4) }
            Group(subviews: content) { rows in
                ForEach(rows) { row in
                    if row.id != rows.first?.id { Hairline() }
                    row
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .environment(\.headingTakesHelp, title != nil)
        .onPreferenceChange(HelpTopicsKey.self) { [$gathered] in $gathered.wrappedValue = $0 }
    }
}
