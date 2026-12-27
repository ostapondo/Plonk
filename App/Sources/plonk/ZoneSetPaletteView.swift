import AppKit
import Carbon.HIToolbox
import SwiftUI

// Every zone set that could go on one screen, drawn small. Arrows or a digit
// to pick one, return to put it on the screen, E to open it in the editor.
//
// The digits match the ⌃⌥⇧1-9 bindings deliberately: those do the same swap
// blind, and this is where the order they use becomes something you can see.
// Edge snapping sits at the top with no digit, because it is a mode rather
// than a set and has no editor to open.
//
// Arrow keys come from a local event monitor for the same reason the command
// palette's do: nothing here is a text field, so SwiftUI's move commands never
// fire on their own.

struct ZoneSetPaletteView: View {
    @ObservedObject var model: AppModel
    let screenIndex: Int
    let onClose: () -> Void

    @State private var selection = 0
    @State private var monitor: Any?

    /// One line of the list. An empty name is edge snapping.
    private struct Row: Identifiable {
        let name: String
        let zones: [ZoneRect]
        let custom: Bool
        var id: String { name }
    }

    private var rows: [Row] {
        [Row(name: "", zones: [], custom: false)]
            + model.zoneSetNames.map {
                Row(
                    name: $0, zones: model.zoneSets[$0] ?? [],
                    custom: model.customZoneSetNames.contains($0))
            }
    }

    /// What the screen is on now. No assignment means the default set.
    private var assigned: String { model.assignedZoneSet(onScreen: screenIndex) }

    var body: some View {
        VStack(spacing: 0) {
            header
            Hairline()
            list
            PaletteFooter(hints: [
                (["↑", "↓"], .zoneSetHintPick), (["↩"], .zoneSetHintUse), (["E"], .zoneSetHintEdit),
                (["N"], .zoneSetHintNew), (["esc"], .zoneSetHintClose),
            ])
        }
        .foregroundStyle(Ink.text)
        .frame(width: 560)
        .floatingPanel()
        .onAppear {
            selection = rows.firstIndex { $0.name == assigned } ?? 0
            startMonitor()
        }
        .onDisappear(perform: stopMonitor)
    }

    private var header: some View {
        HStack(spacing: 12) {
            Text(.zoneSetTitle).font(.system(size: 17, weight: .medium))
            Spacer(minLength: 0)
            Text(screenLabel).font(.system(size: 12)).muted()
        }
        .padding(.horizontal, 20)
        .frame(height: PaletteMetrics.fieldHeight)
    }

    private var screenLabel: String {
        let size = model.screenDescription(screenIndex)
        guard model.screenCount > 1 else { return size }
        return String(
            localized: size.isEmpty
                ? .zoneSetScreen(screenIndex + 1)
                : .zoneSetScreenWithSize(screenIndex + 1, size))
    }

    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        line(row, index: index)
                    }
                }
                .padding(8)
            }
            .frame(maxHeight: 354)
            .onChange(of: selection) { _, index in
                guard rows.indices.contains(index) else { return }
                proxy.scrollTo(rows[index].id, anchor: .center)
            }
        }
    }

    private func line(_ row: Row, index: Int) -> some View {
        let selected = index == selection
        return HStack(spacing: 12) {
            thumbnail(row)
            Text(model.displayName(forZoneSet: row.name)).font(.system(size: 13)).lineLimit(1)
            if row.name == assigned {
                Text(.zoneSetOnThisScreenNow).font(.system(size: 12)).muted().lineLimit(1)
            }
            Spacer(minLength: 0)
            if !row.name.isEmpty {
                Button {
                    edit(row)
                } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: 13))
                        .muted()
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(String(localized: row.custom ? .zoneSetEditThis : .zoneSetEditCopy))
                .accessibilityLabel(Text(row.custom ? .zoneSetEditThis : .zoneSetEditCopy))
            }
            if index < 10 { KeyCaps(parts: ["\(index)"]) }
        }
        .padding(.horizontal, 12)
        .frame(height: 48)
        .rowHighlight(selected)
        .contentShape(Rectangle())
        // A single click only moves the highlight, the same as an arrow key: a
        // relayout moves every window on the screen, and one stray click should
        // not be enough to do that. Return or a double click commits.
        .onTapGesture(count: 2) {
            selection = index
            apply(row)
        }
        .onTapGesture(count: 1) { selection = index }
        .id(row.id)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(model.displayName(forZoneSet: row.name)))
        .accessibilityValue(Text(verbatim: row.name == assigned ? String(localized: .zoneSetOnThisScreenNow) : ""))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { apply(row) }
        .accessibilityActions {
            if !row.name.isEmpty {
                Button(String(localized: row.custom ? .zoneSetEditThis : .zoneSetEditCopy)) { edit(row) }
            }
        }
    }

    private func thumbnail(_ row: Row) -> some View {
        Group {
            if row.zones.isEmpty {
                Image(systemName: "arrow.left.and.line.vertical.and.arrow.right")
                    .font(.system(size: 14))
                    .muted()
            } else {
                ZoneShape(zones: row.zones)
            }
        }
        .frame(width: 48, height: 32)
    }

    // MARK: - Doing something about it

    /// Closes first, and does the work a runloop turn later: a relayout moves
    /// real windows, and the editor opens a window of its own. Neither should
    /// race the teardown of this one.
    private func apply(_ row: Row) {
        onClose()
        let name = row.name
        let screen = screenIndex
        DispatchQueue.main.async { [model] in
            model.actions?.assignZoneSet(name, toScreen: screen)
            HUD.shared.show(model.displayName(forZoneSet: name))
        }
    }

    private func edit(_ row: Row) {
        guard !row.name.isEmpty else { return }
        onClose()
        let name = row.name
        let screen = screenIndex
        DispatchQueue.main.async { [model] in
            model.editZoneSet(named: name, onScreen: screen)
        }
    }

    private func createNew() {
        onClose()
        let screen = screenIndex
        DispatchQueue.main.async { [model] in
            model.actions?.editZoneSet(
                model.freeZoneSetName(base: String(localized: .zoneSetCustom)),
                seed: [ZoneRect(0, 0, 1, 1)], onScreen: screen)
        }
    }

    private func move(_ delta: Int) {
        let count = rows.count
        guard count > 0 else { return }
        selection = (selection + delta).clamped(to: 0...(count - 1))
    }

    private func startMonitor() {
        stopMonitor()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let entries = rows
            switch Int(event.keyCode) {
            case kVK_DownArrow:
                move(1)
                return nil
            case kVK_UpArrow:
                move(-1)
                return nil
            case kVK_Escape:
                onClose()
                return nil
            case kVK_Return, kVK_ANSI_KeypadEnter:
                if entries.indices.contains(selection) { apply(entries[selection]) }
                return nil
            case kVK_ANSI_E:
                if entries.indices.contains(selection) { edit(entries[selection]) }
                return nil
            case kVK_ANSI_N:
                createNew()
                return nil
            default:
                guard let digit = Int(event.charactersIgnoringModifiers ?? ""),
                    entries.indices.contains(digit)
                else { return event }
                apply(entries[digit])
                return nil
            }
        }
    }

    private func stopMonitor() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}
