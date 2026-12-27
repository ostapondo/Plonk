import SwiftUI

/// One row of a workspace: the window, where it goes, and what its app should
/// open on the way up.
struct WorkspaceItemRow: View {
    @ObservedObject var model: AppModel
    let workspace: String
    let index: Int
    let item: WorkspaceItem

    @State private var editing = false
    @State private var urls = ""
    @State private var args = ""

    private var opensSomething: Bool { item.urls?.isEmpty == false || item.args?.isEmpty == false }

    var body: some View {
        HStack(spacing: 10) {
            AppIcon(path: item.bundlePath, size: 20)
            VStack(alignment: .leading, spacing: 0) {
                Text(item.app).font(.system(size: 13)).lineLimit(1)
                Text(placement).font(.system(size: 12)).muted().lineLimit(1)
            }
            Spacer(minLength: 0)
            HStack(spacing: 0) {
                IconButton(symbol: opensSomething ? "doc.text.fill" : "doc.text", label: .workspacesOpenWith) {
                    urls = (item.urls ?? []).joined(separator: "\n")
                    args = (item.args ?? []).joined(separator: "\n")
                    editing = true
                }
                .popover(isPresented: $editing, arrowEdge: .bottom) { editor }
                IconButton(symbol: "minus.circle", label: .workspacesRemove) {
                    model.actions?.removeWorkspaceItem(index, from: workspace)
                }
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(item.app)
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(item.app).font(.system(size: 14, weight: .medium))
            field(.workspacesOpenWithField, text: $urls, hint: .workspacesOpenWithHint)
            field(.workspacesArguments, text: $args, hint: .workspacesArgumentsHint)
            HStack(spacing: 8) {
                Spacer()
                Button(String(localized: .commonCancel)) { editing = false }
                    .buttonStyle(.chip)
                Button(String(localized: .commonSave)) {
                    model.actions?.updateWorkspaceItem(
                        index, in: workspace,
                        urls: lines(urls), args: lines(args))
                    editing = false
                }
                .buttonStyle(.chipProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(16)
        .frame(width: 340)
        .foregroundStyle(Ink.text)
    }

    private func field(
        _ title: LocalizedStringResource, text: Binding<String>,
        hint: LocalizedStringResource
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 13))
            TextEditor(text: text)
                .font(.system(size: 12, design: .monospaced))
                .scrollContentBackground(.hidden)
                .padding(6)
                .frame(height: 60)
                .well()
                .accessibilityLabel(Text(title))
            Text(hint).font(.system(size: 12)).muted().fixedSize(horizontal: false, vertical: true)
        }
    }

    private func lines(_ text: String) -> [String] {
        text.split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    private var placement: String {
        let percent = { (value: Double) in Int((value * 100).rounded()) }
        let frame = String(
            localized: .workspacesPlacement(
                percent(item.w), percent(item.h),
                percent(item.x), percent(item.y)))
        return [display, frame].compactMap { $0 }.joined(separator: String(localized: .commonSeparator))
    }

    /// Where the window goes back to, by name: a display's number changes when
    /// another one is unplugged.
    private var display: String? {
        guard let saved = item.screen else { return nil }
        var index: Int? = saved
        if let uuid = item.screenUUID {
            index = (0..<model.screenCount).first { ScreenIdentity.uuid(forIndex: $0) == uuid }
        }
        guard let index, index < model.screenCount else { return String(localized: .rulesScreenAway) }
        return model.screenName(index)
    }
}
