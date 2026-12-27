import SwiftUI

// Every zone set, to rename, delete and compare. The displays are on top; a
// click on a set puts it on the chosen one. The pencil opens the editor over
// the screen, on a copy when the set is one Plonk ships.

struct ZonePickerView: View {
    @ObservedObject var model: AppModel
    @State private var chosen = 0

    /// Clamped on read: a display can go away while the window is open.
    private var screen: Int { chosen.clamped(to: 0...max(model.screenCount - 1, 0)) }
    private var assigned: String { model.assignedZoneSet(onScreen: screen) }

    private var builtinNames: [String] {
        model.zoneSetNames.filter { !model.customZoneSetNames.contains($0) }
    }

    // Lives across openings, so it reads the glass setting itself rather than
    // keeping whatever it was first drawn with.
    var body: some View { content.glass(from: model) }

    private var content: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    ZoneScreenCards(model: model, screen: Binding(get: { screen }, set: { chosen = $0 }))
                    section(.zoneSetTemplates) {
                        grid {
                            edgeSnapping
                            ForEach(builtinNames, id: \.self) { card($0, custom: false) }
                        }
                    }
                    section(.zoneSetCustom) {
                        if model.customZoneSetNames.isEmpty {
                            Text(.zoneSetEmptyState).font(.system(size: 13)).foregroundStyle(Ink.secondary)
                        } else {
                            grid { ForEach(model.customZoneSetNames, id: \.self) { card($0, custom: true) } }
                        }
                    }
                }
                .padding(24)
            }
            Hairline()
            HStack {
                Spacer()
                Button(String(localized: .zoneSetNewSet)) { model.makeZoneSet(onScreen: screen) }
                    .buttonStyle(.chipProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 14)
        }
        .foregroundStyle(Ink.text)
        .frame(minWidth: 740, minHeight: 540)
        .background(Ink.page)
    }

    private func section<Content: View>(
        _ title: LocalizedStringResource, @ViewBuilder _ content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHead(title: title)
            content()
        }
    }

    private func grid<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 12)], spacing: 12) { content() }
    }

    private var edgeSnapping: some View {
        ZoneSetCard(
            name: String(localized: .zoneSetEdgeSnapping), zones: [], hint: .zoneSetEdgeSnappingSubtitle,
            isSelected: assigned.isEmpty,
            onSelect: { model.actions?.assignZoneSet("", toScreen: screen) })
    }

    private func card(_ name: String, custom: Bool) -> some View {
        ZoneSetCard(
            name: model.displayName(forZoneSet: name),
            zones: model.zoneSets[name] ?? [],
            hint: .zoneSetEmptyCard,
            isSelected: assigned == name,
            onSelect: { model.actions?.assignZoneSet(name, toScreen: screen) },
            isPreviewing: model.previewedZoneSet == name,
            onPreview: { model.actions?.togglePreview(zoneSet: name, onScreen: screen) },
            editTitle: custom ? .zoneSetEditThis : .zoneSetEditCopy,
            onEdit: { model.editZoneSet(named: name, onScreen: screen) },
            onDelete: custom ? { model.actions?.deleteZoneSet(name) } : nil,
            onRename: custom ? { _ = model.actions?.renameZoneSet(name, to: $0) } : nil)
    }
}
