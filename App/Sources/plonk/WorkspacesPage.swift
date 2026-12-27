import SwiftUI

// Where workspaces are captured, inspected and launched.
//
// A workspace is a desk: the apps, every window's frame, and the display each
// one belongs on. So each is drawn as the desk it rebuilds (WorkspaceCard), and
// two of them can be told apart before either name is read.

struct WorkspacesPage: View {
    @ObservedObject var model: AppModel
    @State private var newName = ""
    @State private var expanded: Set<String>

    private let columns = [GridItem(.adaptive(minimum: 300), spacing: 16, alignment: .top)]

    init(model: AppModel, expanded: Set<String> = []) {
        self.model = model
        _expanded = State(initialValue: expanded)
    }

    var body: some View {
        PageShell(title: .pageWorkspaces, help: .workspacesSaveHelp) {
            LineField(title: .workspacesName, text: $newName, onSubmit: save).frame(width: 150)
            Button(String(localized: .commonSave), action: save)
                .buttonStyle(.chipProminent)
                .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
        } content: {
            if !model.accessibilityGranted {
                HStack(spacing: 12) {
                    NoticeText(.warning(.workspacesGrantAccessibility))
                    Spacer(minLength: 0)
                    Button(String(localized: .appGrant), action: PrivacySettings.openAccessibility)
                        .buttonStyle(.chip)
                        .accessibilityLabel(Text(.appGrantNamed(String(localized: .appAccessibility))))
                }
            }
            if model.workspaceNames.isEmpty {
                Text(.workspacesNone)
                    .font(.system(size: 13))
                    .foregroundStyle(Ink.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                LazyVGrid(columns: columns, alignment: .leading, spacing: 16) {
                    ForEach(model.workspaceNames, id: \.self) { name in
                        WorkspaceCard(
                            model: model, name: name, expanded: expanded.contains(name),
                            onToggle: { expanded.formSymmetricDifference([name]) },
                            onRenamed: { new in
                                if expanded.remove(name) != nil { expanded.insert(new) }
                            })
                    }
                }
            }
        }
    }

    private func save() {
        let name = newName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        model.actions?.saveCurrentWorkspace(named: name)
        newName = ""
    }
}
