import SwiftUI

// One saved desk: its name and apps, a picture of where the windows go, and
// the windows themselves once it is opened.
//
// The colours are read back off the geometry, because a workspace stores frames
// and not zone numbers; see DeskMonitors.

struct WorkspaceCard: View {
    @ObservedObject var model: AppModel
    let name: String
    let expanded: Bool
    let onToggle: () -> Void
    let onRenamed: (String) -> Void
    @State private var renaming = false
    @State private var draft = ""
    @State private var deleting = false

    private var items: [WorkspaceItem] { model.config.workspaces[name]?.items ?? [] }

    var body: some View {
        let items = items
        VStack(alignment: .leading, spacing: 12) {
            if renaming { renameForm } else { title(items) }
            DeskMonitors(model: model, items: items).frame(height: 96)
            if expanded { windows(items) }
        }
        .padding(14)
        .card()
        .alert(String(localized: .workspacesDeleteTitle(name)), isPresented: $deleting) {
            Button(String(localized: .commonDelete), role: .destructive) {
                model.actions?.deleteWorkspace(named: name)
            }
            Button(String(localized: .commonCancel), role: .cancel) {}
        } message: {
            Text(.workspacesDeleteDetail)
        }
    }

    private func title(_ items: [WorkspaceItem]) -> some View {
        let apps = Workspace(items: items).apps.joined(separator: ", ")
        let toggleLabel: LocalizedStringResource = expanded ? .workspacesHideWindows : .workspacesShowWindows
        return HStack(spacing: 8) {
            Button(action: onToggle) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(name).font(.system(size: 14, weight: .medium)).lineLimit(1)
                    Text(apps).font(.system(size: 12)).muted().lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(apps)
            .accessibilityHint(Text(toggleLabel))
            Button(String(localized: .workspacesLaunch)) {
                model.actions?.launchWorkspace(named: name, onScreen: nil)
            }
            .buttonStyle(.chip)
            .accessibilityLabel(Text(.workspacesLaunchNamed(name)))
            menu(toggleLabel)
        }
    }

    // MARK: - Menu

    private func menu(_ toggleLabel: LocalizedStringResource) -> some View {
        Menu {
            Button(String(localized: toggleLabel), action: onToggle)
            // The way out when the captured display is gone.
            if model.screenCount > 1 {
                Menu(String(localized: .workspacesLaunchOnMonitor)) {
                    ForEach(0..<model.screenCount, id: \.self) { index in
                        Button(monitorTitle(index)) {
                            model.actions?.launchWorkspace(named: name, onScreen: index)
                        }
                    }
                }
            }
            Button(String(localized: .workspacesRename)) {
                draft = name
                renaming = true
            }
            Button(String(localized: .workspacesRecapture)) {
                model.actions?.saveCurrentWorkspace(named: name)
            }
            Toggle(
                String(localized: .workspacesMoveExisting),
                isOn: Binding(
                    get: { model.config.workspaces[name]?.moveExisting ?? true },
                    set: { model.actions?.setWorkspaceMoveExisting($0, for: name) }
                ))
            Divider()
            Button(String(localized: .commonDelete), role: .destructive) { deleting = true }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Ink.secondary)
                .frame(width: 28, height: 32)
                .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(String(localized: .commonMore))
        .accessibilityLabel(Text(.workspacesMoreFor(name)))
    }

    private func monitorTitle(_ index: Int) -> String {
        let size = model.screenDescription(index)
        return String(
            localized: index == 0
                ? .workspacesMainDisplay(size)
                : .workspacesDisplay(index + 1, size))
    }

    // MARK: - Renaming

    private var renameForm: some View {
        HStack(spacing: 8) {
            LineField(title: .workspacesName, text: $draft, onSubmit: commitRename)
                .onExitCommand { renaming = false }
            Button(String(localized: .commonSave), action: commitRename)
                .buttonStyle(.chipCompact)
                .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
            Button(String(localized: .commonCancel)) { renaming = false }
                .buttonStyle(.chipCompact)
        }
    }

    private func commitRename() {
        let new = draft.trimmingCharacters(in: .whitespaces)
        guard !new.isEmpty, model.actions?.renameWorkspace(name, to: new) == true else { return }
        renaming = false
        onRenamed(new)
    }

    // MARK: - Windows

    private func windows(_ items: [WorkspaceItem]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(Self.summary(items))
                .font(.system(size: 12))
                .muted()
                .padding(.bottom, 4)
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                if index > 0 { Hairline() }
                WorkspaceItemRow(model: model, workspace: name, index: index, item: item)
                    // Removing an item shifts the rows below it; the id
                    // drops their editor state instead of handing it on.
                    .id("\(name)#\(index)#\(item.launchKey)")
            }
        }
    }

    /// Counted parts come from the plural dictionary, and the separator with
    /// them: joining with a hardcoded middot is a decision about the language.
    static func summary(_ items: [WorkspaceItem]) -> String {
        let screens = Set(items.compactMap(\.screen)).count
        var parts = [
            String(localized: .workspacesAppCount(Workspace(items: items).apps.count)),
            String(localized: .workspacesWindowCount(items.count)),
        ]
        if screens > 1 { parts.append(String(localized: .workspacesMonitorCount(screens))) }
        return parts.joined(separator: String(localized: .commonSeparator))
    }
}
