import SwiftUI

/// One explanation in a "?" popover, under the name of the row it is about, or
/// on its own when it is about the whole section.
struct HelpTopic: Equatable {
    var title: LocalizedStringResource?
    let text: LocalizedStringResource
}

/// The "?" beside a heading. Draws nothing when there is nothing to explain.
/// Sections and rows make their own out of `help` and `detail`; build one by
/// hand only outside them.
struct HelpButton: View {
    /// What the popover is about, for VoiceOver.
    let subject: String
    let topics: [HelpTopic]
    @State private var shown = false

    var body: some View {
        if !topics.isEmpty {
            Button {
                shown.toggle()
            } label: {
                Text(verbatim: "?")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Ink.secondary)
                    .frame(width: 20, height: 20)
                    .overlay(Circle().strokeBorder(Ink.line))
                    .contentShape([.interaction, .focusEffect], Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(.commonAbout(subject)))
            .popover(isPresented: $shown, arrowEdge: .bottom) { HelpText(topics: topics) }
        }
    }
}

/// What the popover holds.
struct HelpText: View {
    let topics: [HelpTopic]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(topics.enumerated()), id: \.offset) { _, topic in
                VStack(alignment: .leading, spacing: 1) {
                    if let title = topic.title {
                        Text(title).fontWeight(.medium).foregroundStyle(Ink.text)
                    }
                    Text(topic.text).foregroundStyle(Ink.secondary)
                }
            }
        }
        .font(.system(size: 12))
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: 260, alignment: .leading)
        .padding(14)
    }
}

/// How a row's explanation reaches the "?" of the section it is in.
struct HelpTopicsKey: PreferenceKey {
    static let defaultValue: [HelpTopic] = []

    static func reduce(value: inout [HelpTopic], nextValue: () -> [HelpTopic]) {
        value += nextValue()
    }
}

private struct HeadingTakesHelpKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Whether a heading above this row gathers explanations. A row under no
    /// heading shows its own "?".
    var headingTakesHelp: Bool {
        get { self[HeadingTakesHelpKey.self] }
        set { self[HeadingTakesHelpKey.self] = newValue }
    }
}
