import AppKit
import SwiftUI

// The panel the shortcut guide is shown in: columns of menus, a search field,
// and Escape to dismiss. It floats without taking focus from the app it is
// describing, which is the whole point — the shortcuts stay usable while it
// is up.

struct ShortcutGuideView: View {
    let appName: String
    let items: [ShortcutGuide.Item]
    @State private var query = ""

    private var grouped: [(menu: String, items: [ShortcutGuide.Item])] {
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        let matching =
            needle.isEmpty
            ? items
            : items.filter {
                $0.title.lowercased().contains(needle) || $0.keys.lowercased().contains(needle)
                    || $0.menu.lowercased().contains(needle)
            }
        // Menu order is the order they appear in the bar, which is the order
        // the user already knows.
        return matching.groupedPreservingOrder(by: \.menu).map { ($0.key, $0.elements) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Text(appName).font(.system(size: 17, weight: .medium)).lineLimit(1).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                LineField(title: .guideFilter, text: $query).frame(width: 180)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            Hairline()
            if items.isEmpty {
                Text(.guideNoShortcuts)
                    .foregroundStyle(Ink.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(40)
            } else {
                ScrollView {
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 260), spacing: 32, alignment: .top)],
                        alignment: .leading, spacing: 24
                    ) {
                        ForEach(grouped, id: \.menu) { menu($0.menu, $0.items) }
                    }
                    .padding(20)
                }
            }
            Hairline()
            Text(.guideReadFromMenus)
                .font(.system(size: 12))
                .muted()
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
        }
        .font(.system(size: 13))
        .foregroundStyle(Ink.text)
        .frame(minWidth: 560, minHeight: 380)
        .background(Ink.page)
    }

    private func menu(_ name: String, _ items: [ShortcutGuide.Item]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(name).fontWeight(.medium).muted().padding(.bottom, 4).accessibilityAddTraits(.isHeader)
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if index > 0 { Hairline() }
                HStack(spacing: 8) {
                    Text(item.title).lineLimit(1).truncationMode(.middle)
                    Spacer(minLength: 10)
                    KeyCaps(parts: item.keys.map(String.init))
                }
                .frame(minHeight: 30)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// Floating, non-activating panel: the app being described has to keep focus,
/// or its shortcuts would go to the guide instead.
final class ShortcutGuidePanel: NSPanel {
    var onClose: (() -> Void)?

    init(appName: String, items: [ShortcutGuide.Item]) {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 720, height: 460),
            styleMask: [.titled, .closable, .resizable, .utilityWindow, .nonactivatingPanel],
            backing: .buffered, defer: false)
        title = String(localized: .guideWindowTitle(appName))
        isFloatingPanel = true
        level = .floating
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        contentView = NSHostingView(rootView: ShortcutGuideView(appName: appName, items: items))
        center()
    }

    override func cancelOperation(_ sender: Any?) {
        close()
    }

    override func close() {
        onClose?()
        super.close()
    }
}
