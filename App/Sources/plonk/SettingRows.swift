import SwiftUI

// The rows a `SettingsSection` is made of. A row is a name on the left and a
// control on the right; its `detail` goes behind a "?", and anything that must
// be seen is its `notice`.

/// One row with a control of your own on the right.
///
///     SettingRow(title: .aiLocalApi, detail: .aiConnectHelp) { Text("127.0.0.1").monospaced() }
struct SettingRow<Trailing: View>: View {
    let title: LocalizedStringResource
    /// What the setting does. Read in the popover, not on the page.
    var detail: LocalizedStringResource?
    /// What is true of it now, under the title.
    var notice: Notice?
    /// A symbol in front of the title.
    var icon: String?
    /// Rows that hold a wide control put it under the title instead of beside it.
    var stacked = false
    /// For a control that can give up some of its width: the title takes its
    /// line first. Otherwise the control does, and the title wraps.
    var titleFirst = false
    @ViewBuilder var trailing: Trailing
    @Environment(\.headingTakesHelp) private var headingTakesHelp

    var body: some View {
        Group {
            if stacked {
                VStack(alignment: .leading, spacing: 8) {
                    labels
                    trailing
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: 0) {
                    labels.layoutPriority(titleFirst ? 1 : 0)
                    Spacer(minLength: 12)
                    trailing.layoutPriority(titleFirst ? 0 : 1)
                }
            }
        }
        .padding(.vertical, 6)
        .frame(minHeight: 44)
        .preference(key: HelpTopicsKey.self, value: headingTakesHelp ? topics : [])
    }

    private var topics: [HelpTopic] { detail.map { [HelpTopic(title: title, text: $0)] } ?? [] }

    private var labels: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                if let icon {
                    Image(systemName: icon).muted().frame(width: 20, alignment: .leading).accessibilityHidden(true)
                }
                Text(title).fixedSize(horizontal: false, vertical: true)
                if !headingTakesHelp { HelpButton(subject: String(localized: title), topics: topics) }
            }
            .font(.system(size: 13))
            if let notice { NoticeText(notice) }
        }
    }
}

struct ToggleRow: View {
    let title: LocalizedStringResource
    var detail: LocalizedStringResource?
    var notice: Notice?
    var icon: String?
    @Binding var isOn: Bool

    var body: some View {
        SettingRow(title: title, detail: detail, notice: notice, icon: icon) {
            Toggle(String(localized: title), isOn: $isOn).toggleStyle(.ink)
        }
    }
}

/// A choice out of a menu.
///
///     SelectRow(title: .awakeTurnOffAfter, selection: $minutes, options: [.init(.awakeNever, 0)])
struct SelectRow<Tag: Hashable>: View {
    let title: LocalizedStringResource
    var detail: LocalizedStringResource?
    var notice: Notice?
    @Binding var selection: Tag
    let options: [SelectOption<Tag>]

    var body: some View {
        SettingRow(title: title, detail: detail, notice: notice) {
            SelectMenu(title: title, selection: $selection, options: options)
        }
    }
}

/// A choice small enough to show every option at once; a menu where the row is
/// too narrow for that.
struct SegmentedRow<Tag: Hashable>: View {
    let title: LocalizedStringResource
    var detail: LocalizedStringResource?
    var notice: Notice?
    @Binding var selection: Tag
    let options: [(label: LocalizedStringResource, tag: Tag)]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row { SegmentedChoice(title: title, selection: $selection, options: options) }
            row {
                SelectMenu(
                    title: title, selection: $selection, options: options.map { SelectOption($0.label, $0.tag) })
            }
        }
    }

    private func row<Control: View>(@ViewBuilder _ control: () -> Control) -> some View {
        SettingRow(title: title, detail: detail, notice: notice, trailing: control)
    }
}

/// A colour, and the button that hands it back to whatever it was following.
/// The picker works in colours; config stores "#RRGGBB", so a hand-edited file
/// stays readable.
struct ColorRow: View {
    let title: LocalizedStringResource
    /// What the colour falls back to, drawn in the well while nothing is set.
    let fallback: NSColor
    /// Drawn in the well instead, where it falls back to several colours.
    var several: [NSColor] = []
    /// Where the colour comes from, before one is chosen and after.
    let following: LocalizedStringResource
    let custom: LocalizedStringResource
    /// The name of the colour it falls back to, e.g. "Use the accent".
    let clearTitle: LocalizedStringResource
    let hex: String?
    let commit: (String?) -> Void

    var body: some View {
        SettingRow(title: title, detail: hex == nil ? following : custom) {
            HStack(spacing: 10) {
                ColorPicker(
                    String(localized: title),
                    selection: Binding(
                        get: { Color(nsColor: ZoneAppearance.color(fromHex: hex) ?? fallback) },
                        set: { commit(ZoneAppearance.hex(from: NSColor($0))) }
                    ), supportsOpacity: false
                )
                .labelsHidden()
                .overlay { if hex == nil, !several.isEmpty { stripes } }
                .accessibilityValue(Text(hex == nil ? following : custom))
                Button(String(localized: clearTitle)) { commit(nil) }
                    .buttonStyle(.chipCompact)
                    .disabled(hex == nil)
            }
        }
    }

    /// Covers the colour of the well and not its rim, and lets the click by.
    private var stripes: some View {
        HStack(spacing: 0) {
            ForEach(Array(several.enumerated()), id: \.offset) { Color(nsColor: $1) }
        }
        .clipShape(Capsule())
        .padding(3)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Anything that is not a row: a list of apps, an editor, a paragraph. Keeps
/// the spacing of the rows around it.
struct SettingBlock<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) { content }
            .font(.system(size: 13))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 8)
    }
}
