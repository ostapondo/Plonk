import SwiftUI

// The sidebar: the destinations, the saved workspaces, and Settings at the
// foot with whatever is wrong above it. In a narrow window it is a rail of the
// same icons, each naming itself on hover (RailLabel).

struct MainSidebar: View {
    @ObservedObject var model: AppModel
    /// Icons only. The window collapses to this on its own when it gets narrow.
    let rail: Bool
    @Environment(\.accessibilityReduceMotion) private var still

    /// Clears the traffic lights: the window runs its content under the title
    /// bar, so the first thing in the sidebar would sit behind them.
    static let lights: CGFloat = 50

    var body: some View {
        let navigation = model.navigation
        let open = navigation.destination(ofPage: model.currentPage?.id)?.id
        VStack(alignment: .leading, spacing: 0) {
            Color.clear.frame(height: Self.lights)
            ScrollView {
                VStack(alignment: .leading, spacing: 1) {
                    ForEach(navigation.destinations.filter { !$0.group.atBottom }) {
                        row($0, in: navigation, open: open)
                    }
                    if !rail, model.isEnabled(.workspaces), !model.workspaceNames.isEmpty { saved }
                }
            }
            .scrollIndicators(.never)
            SidebarWarnings(warnings: model.warnings, rail: rail)
            ForEach(navigation.destinations.filter(\.group.atBottom)) {
                row($0, in: navigation, open: open)
            }
            footer
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 8)
        .backgroundPreferenceValue(SidebarSelectionKey.self) { SidebarSelectionPill(anchor: $0) }
        .animation(still ? nil : .spring(response: 0.38, dampingFraction: 0.82), value: open)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(.appPages))
    }

    // MARK: - Destinations

    private func row(
        _ destination: PageNavigation.Destination, in navigation: PageNavigation, open: String?
    ) -> some View {
        let fact = fact(destination.id)
        return SidebarRow(
            title: String(localized: destination.group.title), icon: destination.group.icon,
            badge: fact?.short, badgeDetail: fact?.long,
            dot: destination.id == "agents" && fact != nil,
            selected: destination.id == open, rail: rail
        ) {
            model.selectedPage = navigation.page(opening: destination, from: model.currentPage?.id)
        }
        .help(help(destination.id))
    }

    /// The agents by name, and the zone set in full where the badge is cut.
    private func help(_ id: String) -> String {
        switch id {
        case "zones": return fact(id)?.long ?? ""
        case "agents": return model.connectedAgents.joined(separator: ", ")
        default: return ""
        }
    }

    /// What a destination says about itself: the set the main screen is on, how
    /// many desks are saved, how many agents are connected. Nothing when there
    /// is nothing to count.
    private func fact(_ id: String) -> (short: String, long: String)? {
        switch id {
        case "zones":
            guard let name = model.screenAssignments[0] else { return nil }
            let shown = model.displayName(forZoneSet: name)
            return (shown, shown)
        case "workspaces":
            let count = model.workspaceNames.count
            return count == 0 ? nil : (String(count), String(localized: .appSavedCount(count)))
        case "agents":
            let count = model.connectedAgents.count
            return count == 0 ? nil : (String(count), String(localized: .appAgentCount(count)))
        default: return nil
        }
    }

    // MARK: - Saved workspaces

    /// A row opens the Workspaces page, where each one has its own Launch
    /// button. Launching opens apps and moves windows, and a sidebar click is
    /// too easy to land by accident for that.
    private var saved: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(.appSaved)
                .font(.system(size: 12))
                .muted()
                .padding(.horizontal, 10)
                .padding(.top, 10)
                .padding(.bottom, 2)
            ForEach(model.workspaceNames.prefix(4), id: \.self) { name in
                let opens = String(localized: .appOpenWorkspace(name))
                SidebarRow(title: name, icon: "rectangle.on.rectangle", spoken: opens, rail: false) {
                    model.selectedPage = "workspaces"
                }
                .help(opens)
            }
        }
    }

    // MARK: - Footer

    /// What is installed, and the way to say something is wrong with it.
    @ViewBuilder private var footer: some View {
        if rail {
            SidebarRow(title: String(localized: .appReportBug), icon: "ladybug", rail: true) {
                model.actions?.reportBug()
            }
        } else {
            HStack(spacing: 8) {
                PlonkCube().frame(height: 15)
                Text(
                    model.appVersion.isEmpty
                        ? String(localized: .appName)
                        : String(localized: .appNameVersion(model.appVersion))
                )
                .font(.system(size: 12))
                .muted()
                .lineLimit(1)
                Spacer(minLength: 0)
                Button {
                    model.actions?.reportBug()
                } label: {
                    Image(systemName: "ladybug")
                        .font(.system(size: 13))
                        .muted()
                        .frame(width: 26, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(.appReportBug))
                .help(String(localized: .appReportBug))
            }
            .padding(.leading, 11)
            .padding(.trailing, 4)
            .frame(height: 36)
            .overlay(alignment: .top) { Hairline() }
        }
    }
}
