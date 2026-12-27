import SwiftUI

// The pieces a settings page is built from now that pages are cards on a page
// rather than a macOS grouped Form.
//
// A Form gives every row the same split between a label and a control, which is
// why the old pages had sliders wrapping onto their own line and 84-point
// fields stretched across the window. These rows decide their own layout, and
// the card decides where the lines between them go.

/// The scroll a page is laid out in: one column, one set of margins, one
/// spacing between whatever is in it. A page that rolled its own put its cards
/// on a different rhythm to the page beside it.
///
/// Lazy: a page is laid out card by card as it scrolls into view, so opening it
/// costs the cards on screen and not the whole page. Zones went from half a
/// second to under a tenth.
struct PageScroll<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(22)
        }
    }
}

/// Every page opens the same way: what it is, in display weight, and one line
/// saying what it is for. Zones names the set, Workspaces names itself, and the
/// rest follow — a page that opened straight into a list of switches gave no
/// answer to "what is this page", which is the question a sidebar entry asks.
struct PageShell<Content: View>: View {
    let title: LocalizedStringResource
    var subtitle: LocalizedStringResource?
    @ViewBuilder var content: Content

    var body: some View {
        PageScroll {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 27, weight: .semibold))
                    .kerning(-0.5)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            content
        }
    }
}

/// A card of rows with an optional heading and a note underneath.
struct SettingsCard<Content: View>: View {
    var title: LocalizedStringResource?
    var note: LocalizedStringResource?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            // Leading, and stated: a bare VStack centres its children, so any
            // block narrower than the card drifted into the middle of it.
            VStack(alignment: .leading, spacing: 0) {
                if let title {
                    HStack {
                        Eyebrow(title)
                        Spacer()
                    }
                    .padding(.horizontal, 13)
                    .padding(.top, 11)
                    .padding(.bottom, 9)
                }
                content
            }
            .card()
            if let note {
                Text(note)
                    .font(.caption)
                    .muted()
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 3)
            }
        }
    }
}

/// A heading inside a card, for a card holding several sections of one
/// subject: the eyebrow, the rows under it, and the section's explanation
/// right under its own rows instead of floating beneath the whole card.
struct CardSection<Content: View>: View {
    let title: LocalizedStringResource
    var note: LocalizedStringResource?
    /// The first section sits straight under the card's edge; a divider there
    /// would double it.
    var first = false
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !first { Divider() }
            HStack {
                Eyebrow(title)
                Spacer()
            }
            .padding(.horizontal, 13)
            .padding(.top, 11)
            .padding(.bottom, 9)
        }
        SettingBlock { content }
        if let note {
            Text(note)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 13)
                .padding(.top, 2)
                .padding(.bottom, 11)
        }
    }
}

/// One row: a name, an optional second line, and whatever control belongs on
/// the right. The hairline is drawn above, so a card never ends with one.
struct SettingRow<Trailing: View>: View {
    let title: LocalizedStringResource
    var detail: LocalizedStringResource?
    /// Rows that hold a wide control put it under the title instead of beside it.
    var stacked = false
    @ViewBuilder var trailing: Trailing

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            if stacked {
                // Leading, and stated: a VStack takes the width of its widest
                // child, and the row's own VStack then centred it in the card.
                VStack(alignment: .leading, spacing: 8) {
                    labels
                    trailing
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 13)
                .padding(.vertical, 10)
            } else {
                HStack(spacing: 12) {
                    labels
                    Spacer(minLength: 12)
                    trailing
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 10)
            }
        }
    }

    private var labels: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 12.5))
            if let detail {
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct ToggleRow: View {
    let title: LocalizedStringResource
    var detail: LocalizedStringResource?
    @Binding var isOn: Bool

    var body: some View {
        SettingRow(title: title, detail: detail) {
            Toggle("", isOn: $isOn).labelsHidden().toggleStyle(.switch).controlSize(.small)
        }
    }
}

/// A colour, and the button that hands it back to whatever it was following.
/// The picker works in colours; config stores "#RRGGBB", so a hand-edited file
/// stays readable.
///
/// The second line names where the colour is coming from in both states. Drawn
/// only while nothing was set, it meant picking a colour shortened the row and
/// shifted everything under it up by a line.
struct ColorRow: View {
    let title: LocalizedStringResource
    /// What the colour falls back to, drawn in the well while nothing is set.
    let fallback: NSColor
    /// The second line, before a colour is chosen and after.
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
                    "",
                    selection: Binding(
                        get: { Color(nsColor: ZoneAppearance.color(fromHex: hex) ?? fallback) },
                        set: { commit(ZoneAppearance.hex(from: NSColor($0))) }
                    ), supportsOpacity: false
                )
                .labelsHidden()
                Button(String(localized: clearTitle)) { commit(nil) }
                    .controlSize(.small)
                    .disabled(hex == nil)
            }
        }
    }
}

/// A choice small enough to show every option at once.
struct SegmentedRow<Tag: Hashable>: View {
    let title: LocalizedStringResource
    var detail: LocalizedStringResource?
    @Binding var selection: Tag
    let options: [(label: LocalizedStringResource, tag: Tag)]
    /// Long option labels need the width of the row rather than the right-hand
    /// third of it.
    var stacked = false

    var body: some View {
        SettingRow(title: title, detail: detail, stacked: stacked) {
            Picker("", selection: $selection) {
                ForEach(options, id: \.tag) { option in
                    Text(option.label).tag(option.tag)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize(horizontal: !stacked, vertical: false)
        }
    }
}

/// Anything that is not a row: a shortcut list, a colour picker, an editor.
/// Keeps the padding and the hairline consistent with the rows around it.
struct SettingBlock<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            VStack(alignment: .leading, spacing: 8) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 13)
                .padding(.vertical, 10)
        }
    }
}

/// Two cards side by side where both get room to say what is in them, and one
/// under the other where they do not. Measured on the row itself rather than
/// on the window: the sidebar and the insets have already taken their share.
struct Columns<Leading: View, Trailing: View>: View {
    var breakpoint: CGFloat = 640
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing
    @State private var width: CGFloat = 0

    var body: some View {
        Group {
            if width >= breakpoint {
                HStack(alignment: .top, spacing: 12) {
                    leading
                    trailing
                }
            } else {
                VStack(alignment: .leading, spacing: 16) {
                    leading
                    trailing
                }
            }
        }
        .frame(maxWidth: .infinity)
        .background(
            GeometryReader { geo in
                Color.clear
                    .onAppear { width = geo.size.width }
                    .onChange(of: geo.size.width) { width = $0 }
            })
    }
}
