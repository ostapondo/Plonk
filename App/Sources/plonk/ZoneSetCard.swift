import SwiftUI

/// One set in the window that manages them: its picture, which puts it on the
/// screen, and what else can be done with it.
struct ZoneSetCard: View {
    let name: String
    let zones: [ZoneRect]
    /// Said in the picture where there are no zones to draw.
    let hint: LocalizedStringResource
    let isSelected: Bool
    let onSelect: () -> Void
    var isPreviewing = false
    var onPreview: (() -> Void)?
    var editTitle: LocalizedStringResource = .zoneSetEditThis
    var onEdit: (() -> Void)?
    var onDelete: (() -> Void)?
    var onRename: ((String) -> Void)?

    @State private var renaming = false
    @State private var draftName = ""
    @State private var deleting = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 0) {
                if renaming {
                    LineField(title: .zoneSetNameField, text: $draftName, compact: true, onSubmit: commitRename)
                        .onExitCommand { renaming = false }
                } else {
                    Text(name).font(.system(size: 13, weight: .medium)).lineLimit(1).help(name)
                    Spacer(minLength: 4)
                    buttons
                }
            }
            .frame(height: 28)
            picture
        }
        .padding(10)
        .background(shape.fill(Ink.control))
        .overlay(shape.strokeBorder(isSelected ? Ink.text : Ink.line, lineWidth: isSelected ? 2 : 1))
        .contentShape(shape)
        .onTapGesture(perform: onSelect)
        .contextMenu {
            if onRename != nil {
                Button(String(localized: .zoneSetRename)) {
                    draftName = name
                    renaming = true
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityAction(.default, onSelect)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Ink.panelRadius, style: .continuous)
    }

    @ViewBuilder private var buttons: some View {
        if let onPreview {
            IconButton(
                symbol: isPreviewing ? "eye.fill" : "eye", label: .zoneSetShowOnScreen, on: isPreviewing,
                action: onPreview)
        }
        if let onEdit { IconButton(symbol: "pencil", label: editTitle, action: onEdit) }
        if let onDelete {
            IconButton(symbol: "trash", label: .commonDelete) { deleting = true }
                .alert(String(localized: .zoneSetDeleteTitle(name)), isPresented: $deleting) {
                    Button(String(localized: .commonDelete), role: .destructive, action: onDelete)
                    Button(String(localized: .commonCancel), role: .cancel) {}
                } message: {
                    Text(.zoneSetDeleteDetail)
                }
        }
    }

    private var picture: some View {
        Group {
            if zones.isEmpty {
                Text(hint)
                    .font(.system(size: 12))
                    .muted()
                    .multilineTextAlignment(.center)
                    .padding(8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ZoneShape(zones: zones, coloured: isSelected, spacing: 3, radius: 4).padding(3)
            }
        }
        .aspectRatio(16.0 / 10.0, contentMode: .fit)
        .well(radius: 8)
    }

    private func commitRename() {
        let trimmed = draftName.trimmingCharacters(in: .whitespaces)
        renaming = false
        guard !trimmed.isEmpty, trimmed != name else { return }
        onRename?(trimmed)
    }
}
