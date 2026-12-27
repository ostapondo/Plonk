import SwiftUI

/// What the panel is showing now. The controller writes it; the view reads.
final class StatusPanelState: ObservableObject {
    @Published var content: StatusPanelContent
    @Published var layout: StatusPanelLayout
    /// What the keyboard is on. Nil until a key moves it.
    @Published var selection: StatusPanelItem?

    init(content: StatusPanelContent, available: CGFloat = .infinity) {
        self.content = content
        layout = StatusPanelLayout(content, available: available)
    }
}

// The panel under the menu bar icon: send the front window to a zone, change
// the zone set, bring up a workspace, and the tools worth one click. What is
// on it is StatusPanelContent's to say, and how tall, StatusPanelLayout's.

struct StatusPanelView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var state: StatusPanelState
    let press: (StatusPanelItem) -> Void
    @AccessibilityFocusState private var spoken: StatusPanelItem?

    private var content: StatusPanelContent { state.content }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(content.grants, id: \.self) { grant($0) }
            if let zones = content.zones {
                header(zones)
                StatusPanelCanvas(
                    zones: zones, enabled: content.canSend, selection: state.selection,
                    spoken: $spoken, press: press
                )
                .frame(height: state.layout.canvasHeight)
                sets(zones.sets)
            }
            if !content.workspaces.isEmpty {
                if content.zones != nil { Hairline() }
                workspaces
            }
            if !content.tiles.isEmpty { tiles }
        }
        .padding(StatusPanelLayout.padding)
        .frame(width: StatusPanelLayout.width, height: state.layout.height, alignment: .top)
        .foregroundStyle(Ink.text)
        .floatingPanel(radius: Ink.cornerRadius)
        .glass(from: model)
        // A screen reader follows the arrow keys rather than being left behind.
        .onChange(of: state.selection) { _, item in spoken = item }
    }

    private func grant(_ grant: StatusPanelContent.Grant) -> some View {
        let title: LocalizedStringResource = grant == .accessibility ? .appAccessibility : .appScreenRecording
        return HStack(spacing: 8) {
            NoticeText(.warning(title))
            Spacer(minLength: 0)
            Button(String(localized: .appGrant)) { press(.grant(grant)) }
                .buttonStyle(.chipCompact)
                .accessibilityLabel(Text(.appGrantNamed(String(localized: title))))
                .ringed(state.selection == .grant(grant), radius: 12)
                .accessibilityFocused($spoken, equals: .grant(grant))
        }
        .padding(.horizontal, 4)
        .frame(height: StatusPanelLayout.grantHeight, alignment: .top)
    }

    // MARK: - Zones

    private func header(_ zones: StatusPanelContent.Zones) -> some View {
        HStack(spacing: 8) {
            headline(zones)
                .fontWeight(.medium)
                .truncationMode(.middle)
            Spacer(minLength: 0)
            if !zones.zones.isEmpty, movable {
                Text(zones.title).muted().layoutPriority(-1)
            }
        }
        .font(.system(size: 13))
        .lineLimit(1)
        .padding(.horizontal, 4)
        .frame(height: StatusPanelLayout.headerHeight, alignment: .top)
    }

    /// Without Accessibility no window can be sent, so the header only names
    /// the set.
    private var movable: Bool { !content.grants.contains(.accessibility) }

    private func headline(_ zones: StatusPanelContent.Zones) -> Text {
        if zones.zones.isEmpty { return Text(.zoneSetEdgeSnapping) }
        guard movable else { return Text(zones.title) }
        switch zones.front {
        case .window(let app): return Text(.menuSendTo(app))
        case .none: return Text(.menuNoWindow)
        case .excluded(let app): return Text(.menuExcluded(app))
        }
    }

    private func sets(_ sets: [StatusPanelContent.ZoneSet]) -> some View {
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: 0), count: StatusPanelContent.setsPerRow)
        return list(rows: state.layout.setRows, of: StatusPanelLayout.setHeight, count: sets.count) {
            LazyVGrid(columns: columns, spacing: 0) {
                ForEach(sets, id: \.name) { set in
                    StatusPanelSet(set: set) { press(.zoneSet(set.name)) }
                        .ringed(state.selection == .zoneSet(set.name), radius: 7)
                        .accessibilityFocused($spoken, equals: .zoneSet(set.name))
                        .frame(height: StatusPanelLayout.setHeight)
                        .id(StatusPanelItem.zoneSet(set.name))
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(.zoneSetTitle))
    }

    // MARK: - Workspaces

    private var workspaces: some View {
        list(
            rows: state.layout.workspaceRows, of: StatusPanelLayout.workspaceHeight,
            count: content.workspaces.count
        ) {
            VStack(spacing: 0) {
                ForEach(content.workspaces, id: \.name) { workspace in
                    StatusPanelWorkspace(workspace: workspace) { press(.workspace(workspace.name)) }
                        .ringed(state.selection == .workspace(workspace.name), radius: 6)
                        .accessibilityFocused($spoken, equals: .workspace(workspace.name))
                        .frame(height: StatusPanelLayout.workspaceHeight)
                        .id(StatusPanelItem.workspace(workspace.name))
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(.pageWorkspaces))
    }

    /// A section that scrolls once it has more rows than there is room for,
    /// opening on the one in use and following the arrow keys.
    private func list<Content: View>(
        rows: CGFloat, of rowHeight: CGFloat, count: Int, @ViewBuilder _ rowsView: () -> Content
    ) -> some View {
        let rowsView = rowsView()
        return ScrollViewReader { proxy in
            ScrollView { rowsView }
                .scrollBounceBehavior(.basedOnSize)
                .onAppear {
                    if let current = content.zones?.sets.first(where: \.current) {
                        proxy.scrollTo(StatusPanelItem.zoneSet(current.name))
                    }
                }
                .onChange(of: state.selection) { _, item in
                    if let item { proxy.scrollTo(item) }
                }
        }
        .frame(height: rows * rowHeight)
        .padding(.vertical, StatusPanelLayout.sectionPadding)
    }

    // MARK: - Tools

    private var tiles: some View {
        HStack(spacing: 6) {
            ForEach(content.tiles, id: \.self) { tile in
                StatusPanelTile(
                    tile: tile, awake: content.awake,
                    keys: tile.action.flatMap { model.hotkeyParts[$0.rawValue] } ?? [],
                    status: String(localized: model.awakeStatus)
                ) { press(.tile(tile)) }
                .ringed(state.selection == .tile(tile), radius: Ink.radius)
                .accessibilityFocused($spoken, equals: .tile(tile))
            }
        }
        .frame(height: StatusPanelLayout.tileHeight)
        .padding(.top, 4)
    }
}
