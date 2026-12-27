import SwiftUI

/// One line of a `SelectMenu`.
struct SelectOption<Tag: Hashable> {
    let label: String
    let tag: Tag

    init(_ label: LocalizedStringResource, _ tag: Tag) {
        self.init(verbatim: String(localized: label), tag)
    }

    /// For a name that is not ours to translate: an agent, a language, an app.
    init(verbatim label: String, _ tag: Tag) {
        self.label = label
        self.tag = tag
    }
}

/// One choice out of many, showing the one that is made. In a settings row use
/// `SelectRow`.
///
///     SelectMenu(title: .shotPinMode, selection: $mode, options: ShotPinMode.allCases.map { .init($0.title, $0) })
struct SelectMenu<Tag: Hashable>: View {
    let title: LocalizedStringResource
    @Binding var selection: Tag
    /// Each inner list is set off from the next by a divider.
    let sections: [[SelectOption<Tag>]]

    init(title: LocalizedStringResource, selection: Binding<Tag>, options: [SelectOption<Tag>]) {
        self.init(title: title, selection: selection, sections: [options])
    }

    init(title: LocalizedStringResource, selection: Binding<Tag>, sections: [[SelectOption<Tag>]]) {
        self.title = title
        _selection = selection
        self.sections = sections
    }

    private var current: String { sections.joined().first { $0.tag == selection }?.label ?? "" }

    var body: some View {
        Menu {
            ForEach(Array(sections.enumerated()), id: \.offset) { index, options in
                if index > 0 { Divider() }
                ForEach(options, id: \.tag) { option in
                    // A toggle is what a menu draws a check mark beside.
                    Toggle(
                        option.label,
                        isOn: Binding(get: { option.tag == selection }, set: { _ in selection = option.tag }))
                }
            }
        } label: {
            Text(current)
        }
        .menuStyle(.button)
        .buttonStyle(SelectButtonStyle())
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel(Text(title))
        .accessibilityValue(current)
    }
}

/// The look of a select, for a menu that has to be built by hand.
struct SelectButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        SelectLabel(configuration: configuration)
    }

    private struct SelectLabel: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.isEnabled) private var enabled

        var body: some View {
            HStack(spacing: 8) {
                configuration.label.font(.system(size: 13)).lineLimit(1).foregroundStyle(Ink.text)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Ink.secondary)
                    .accessibilityHidden(true)
            }
            .fixedSize()
            .padding(.leading, 13)
            .padding(.trailing, 11)
            .frame(height: 28)
            .glassCapsule(.control)
            .contentShape([.interaction, .focusEffect], Capsule(style: .circular))
            .opacity(enabled ? 1 : 0.4)
        }
    }
}
