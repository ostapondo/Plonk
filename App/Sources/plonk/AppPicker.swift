import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// What ActiveApps and ExcludedApps share: finding an app to add and drawing
/// the row it becomes.
enum AppPicker {
    static var runningApps: [NSRunningApplication] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.bundleIdentifier != nil }
            .sorted { ($0.localizedName ?? "") < ($1.localizedName ?? "") }
    }

    /// Opens Applications and returns what the user picked, empty on cancel.
    static func chooseApps(prompt: LocalizedStringResource) -> [URL] {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = String(localized: prompt)
        guard panel.runModal() == .OK else { return [] }
        return panel.urls
    }

    /// Name and icon for an installed bundle id. Nil for a bare word or an
    /// app that has since been uninstalled, which leaves the id to speak for
    /// itself.
    static func installedApp(for id: String) -> (name: String, icon: NSImage)? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return nil }
        let name = FileManager.default.displayName(atPath: url.path)
        return (
            name.replacingOccurrences(of: ".app", with: ""),
            NSWorkspace.shared.icon(forFile: url.path)
        )
    }
}

/// The button that adds an app to a list: pick it from Applications, off what
/// is running, or type a name for a helper process or a word that covers a
/// family of apps. What is handed back is the bundle id where there is one,
/// because it survives the app being renamed or localized, and the typed word
/// otherwise.
struct AppAdder: View {
    let title: LocalizedStringResource
    /// The button on the open panel, e.g. "Exclude".
    let prompt: LocalizedStringResource
    let onAdd: (String) -> Void
    @State private var typing = false
    @State private var typed = ""
    /// What is running, taken when the button appears and when the workspace
    /// says it changed: asking NSWorkspace inside `body` walked every process
    /// on each redraw of the page.
    @State private var running: [NSRunningApplication] = []

    var body: some View {
        Menu {
            Button(String(localized: .excludedChooseApp), action: chooseApp)
            Menu(String(localized: .excludedAddRunning)) {
                ForEach(running, id: \.bundleIdentifier) { app in
                    Button(app.localizedName ?? String(localized: .excludedUnnamed)) {
                        add(app.bundleIdentifier ?? app.localizedName ?? "")
                    }
                }
            }
            // The escape hatch for anything the other two cannot reach.
            Button(String(localized: .excludedOrType)) { typing = true }
        } label: {
            Text(title)
        }
        .menuStyle(.button)
        .buttonStyle(.chip)
        .menuIndicator(.hidden)
        .fixedSize()
        .popover(isPresented: $typing, arrowEdge: .bottom) { typedName }
        .onAppear { running = AppPicker.runningApps }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didLaunchApplicationNotification)) {
            _ in
            running = AppPicker.runningApps
        }
        .onReceive(
            NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didTerminateApplicationNotification)
        ) { _ in
            running = AppPicker.runningApps
        }
    }

    private var typedName: some View {
        HStack(spacing: 8) {
            TextField(String(localized: .excludedOrType), text: $typed)
                .textFieldStyle(.roundedBorder)
                .frame(width: 190)
                .onSubmit { add(typed) }
            Button(String(localized: .excludedAdd)) { add(typed) }
                .buttonStyle(.chip)
                .disabled(typed.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(14)
    }

    private func chooseApp() {
        for url in AppPicker.chooseApps(prompt: prompt) {
            add(Bundle(url: url)?.bundleIdentifier ?? url.deletingPathExtension().lastPathComponent)
        }
    }

    private func add(_ raw: String) {
        let pattern = raw.trimmingCharacters(in: .whitespaces)
        typed = ""
        guard !pattern.isEmpty else { return }
        typing = false
        onAdd(pattern)
    }
}

struct AppRow<Subtitle: View>: View {
    let title: String
    let icon: NSImage?
    let removeHelp: LocalizedStringResource
    let onRemove: () -> Void
    @ViewBuilder let subtitle: () -> Subtitle

    var body: some View {
        HStack(spacing: 10) {
            if let icon {
                Image(nsImage: icon).resizable().frame(width: 20, height: 20)
            } else {
                Image(systemName: "questionmark.app.dashed")
                    .frame(width: 20)
                    .foregroundStyle(Ink.secondary)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                subtitle()
                    .font(.caption)
                    .foregroundStyle(Ink.secondary)
            }
            Spacer(minLength: 8)
            Button(action: onRemove) {
                Image(systemName: "minus.circle.fill")
            }
            .buttonStyle(.borderless)
            .foregroundStyle(Ink.secondary)
            .accessibilityLabel(Text(removeHelp))
            .help(String(localized: removeHelp))
        }
    }
}
