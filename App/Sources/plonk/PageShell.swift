import SwiftUI

// How a page is laid out: one scroll, one set of margins, a title with its
// actions, then sections.

private struct NarrowWindowKey: EnvironmentKey {
    static let defaultValue = false
}

private struct PageTabsKey: EnvironmentKey {
    static let defaultValue: PageTabs? = nil
}

extension EnvironmentValues {
    /// Whether the window is narrow enough for the icon rail. Pages have less
    /// margin then, and may fold a row of choices into a menu.
    var narrowWindow: Bool {
        get { self[NarrowWindowKey.self] }
        set { self[NarrowWindowKey.self] = newValue }
    }

    /// The tabs of the destination this page belongs to, when it has any.
    var pageTabs: PageTabs? {
        get { self[PageTabsKey.self] }
        set { self[PageTabsKey.self] = newValue }
    }
}

/// The pages that share a destination, drawn as tabs under its name.
struct PageTabs {
    let title: LocalizedStringResource
    let options: [(label: LocalizedStringResource, tag: String)]
    let selection: Binding<String>
}

/// The scroll a page is laid out in. `PageShell` is this with a title on top;
/// Home, which opens with a picture, uses it bare.
///
/// Lazy: a page is laid out section by section as it scrolls into view, so
/// opening it costs what is on screen and not the whole page.
struct PageScroll<Content: View>: View {
    @ViewBuilder var content: Content
    @Environment(\.narrowWindow) private var narrow

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, narrow ? 20 : 32)
                .padding(.vertical, 24)
        }
    }
}

/// Every page opens the same way: what it is, what can be done with it on the
/// right, then its sections. The actions go under the title where they do not
/// fit beside it.
///
///     PageShell(title: .pageRuler, help: .rulerHelp) {
///         Button(String(localized: .rulerMeasure)) { … }.buttonStyle(.chipProminent)
///     } content: {
///         SettingsSection(title: .rulerDetection) { … }
///     }
///
/// Under Capture, Agents and Settings the title drawn is the destination's, and
/// the tabs follow it; the page's own title is on its tab.
struct PageShell<Actions: View, Content: View>: View {
    private let title: Text
    private let name: String
    private let subtitle: Text?
    private let help: LocalizedStringResource?
    private let actions: Actions
    private let content: Content
    @Environment(\.pageTabs) private var tabs

    /// `subtitle` is a fact and stays on the page; `help` is an explanation
    /// and goes behind the "?" beside the title.
    init(
        title: LocalizedStringResource, subtitle: LocalizedStringResource? = nil,
        help: LocalizedStringResource? = nil,
        @ViewBuilder actions: () -> Actions, @ViewBuilder content: () -> Content
    ) {
        self.init(
            verbatim: String(localized: title), subtitle: subtitle.map { String(localized: $0) }, help: help,
            actions: actions, content: content)
    }

    /// For a page named after something of the user's, like a zone set.
    init(
        verbatim title: String, subtitle: String? = nil, help: LocalizedStringResource? = nil,
        @ViewBuilder actions: () -> Actions, @ViewBuilder content: () -> Content
    ) {
        self.title = Text(title)
        name = title
        self.subtitle = subtitle.map { Text($0) }
        self.help = help
        self.actions = actions()
        self.content = content()
    }

    var body: some View {
        PageScroll {
            VStack(alignment: .leading, spacing: 12) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        titles.fixedSize()
                        Spacer(minLength: 16)
                        FlowLayout { actions }
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        titles
                        FlowLayout { actions }
                    }
                }
                if let tabs, tabs.options.count > 1 {
                    TabBar(selection: tabs.selection, options: tabs.options)
                }
            }
            content
        }
    }

    private var titles: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 10) {
                (tabs.map { Text($0.title) } ?? title)
                    .font(.system(size: 28, weight: .medium))
                    .kerning(-0.28)
                    .frame(minHeight: 32)
                    .accessibilityAddTraits(.isHeader)
                HelpButton(subject: name, topics: help.map { [HelpTopic(text: $0)] } ?? [])
            }
            if let subtitle {
                subtitle.font(.system(size: 12)).muted().fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

extension PageShell where Actions == EmptyView {
    init(
        title: LocalizedStringResource, subtitle: LocalizedStringResource? = nil,
        help: LocalizedStringResource? = nil, @ViewBuilder content: () -> Content
    ) {
        self.init(title: title, subtitle: subtitle, help: help, actions: { EmptyView() }, content: content)
    }
}
