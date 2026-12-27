import SwiftUI

/// One page of the main window. A new module registers its page in
/// `SettingsPages`; the id is what the palette, the menus and the code open it
/// by, so it never changes.
struct SettingsPage: Identifiable {
    let id: String
    let title: LocalizedStringResource
    /// The name on its tab, where the page's own title would repeat the
    /// destination's or say too much.
    var tab: LocalizedStringResource?
    /// The destination it belongs to, by SettingsGroup id.
    let parent: String
    let make: (AppModel) -> AnyView
}

/// A sidebar destination. Its pages are the ones naming it as their parent.
struct SettingsGroup: Identifiable {
    let id: String
    let title: LocalizedStringResource
    let icon: String
    /// Set apart from the rest, at the foot of the sidebar.
    var atBottom = false
}

/// What the sidebar and the tabs show for the pages there are right now. Given
/// only the visible pages, so a page whose feature is off has no tab, and a
/// destination with none left is not listed.
struct PageNavigation {
    struct Destination: Identifiable {
        let group: SettingsGroup
        let pages: [SettingsPage]
        var id: String { group.id }
    }

    let destinations: [Destination]

    init(groups: [SettingsGroup], visiblePages: [SettingsPage]) {
        destinations = groups.compactMap { group in
            let pages = visiblePages.filter { $0.parent == group.id }
            return pages.isEmpty ? nil : Destination(group: group, pages: pages)
        }
    }

    /// The destination a page is a tab of.
    func destination(ofPage id: String?) -> Destination? {
        destinations.first { $0.pages.contains { $0.id == id } }
    }

    /// The page a click on a destination opens: the one already open when it
    /// is in there, or else the first.
    func page(opening destination: Destination, from current: String?) -> String {
        destination.pages.first { $0.id == current }?.id ?? destination.pages[0].id
    }

    /// The tabs over a page: its destination's pages. Nil for a destination
    /// that is always one page. One that is down to its last page keeps its own
    /// name over it, so Agents stays Agents with Voice off.
    func tabs(forPage id: String?, all pages: [SettingsPage], selection: Binding<String>) -> PageTabs? {
        guard let destination = destination(ofPage: id),
            pages.filter({ $0.parent == destination.id }).count > 1
        else { return nil }
        return PageTabs(
            title: destination.group.title,
            options: destination.pages.map { (label: $0.tab ?? $0.title, tag: $0.id) },
            selection: selection)
    }
}

extension AppModel {
    /// The pages worth showing: every one whose feature is on, and every one
    /// that has no feature to be off.
    var visiblePages: [SettingsPage] {
        settingsPages.filter { page in Feature.owning(page: page.id).map(isEnabled) ?? true }
    }

    /// The page on show, or the first one before anything has been picked. A
    /// page whose feature was just switched off gives way to the first.
    var currentPage: SettingsPage? {
        let pages = visiblePages
        return pages.first { $0.id == selectedPage } ?? pages.first
    }

    var navigation: PageNavigation {
        PageNavigation(groups: settingsGroups, visiblePages: visiblePages)
    }

    /// The tabs the open page sits under.
    var currentTabs: PageTabs? {
        let current = currentPage?.id
        return navigation.tabs(
            forPage: current, all: settingsPages,
            selection: Binding(get: { current ?? "" }, set: { [weak self] in self?.selectedPage = $0 }))
    }
}
