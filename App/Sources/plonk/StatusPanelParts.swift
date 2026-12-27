import SwiftUI

// The pieces of the panel under the menu bar icon.

extension View {
    /// Where the keyboard is.
    func ringed(_ on: Bool, radius: CGFloat, colour: Color = Ink.accent) -> some View {
        overlay {
            if on {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(colour, lineWidth: 2)
                    .allowsHitTesting(false)
            }
        }
    }
}

/// The screen to scale, each zone a button that sends the window there.
struct StatusPanelCanvas: View {
    let zones: StatusPanelContent.Zones
    let enabled: Bool
    let selection: StatusPanelItem?
    var spoken: AccessibilityFocusState<StatusPanelItem?>.Binding
    let press: (StatusPanelItem) -> Void
    @State private var hovered: Int?

    var body: some View {
        if zones.zones.isEmpty {
            Text(.zoneSetEdgeHint)
                .font(.system(size: 12))
                .foregroundStyle(Ink.secondary)
                .multilineTextAlignment(.leading)
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .background(well)
        } else {
            GeometryReader { geo in
                ZStack(alignment: .topLeading) {
                    ForEach(Array(zones.zones.enumerated()), id: \.offset) { index, zone in
                        button(index, zone, in: geo.size)
                            // The smaller of two that overlap stays reachable,
                            // as it does under a drag.
                            .zIndex(1 - zone.w * zone.h)
                    }
                }
            }
            .padding(2)
            .background(well)
            .opacity(enabled ? 1 : 0.4)
            .disabled(!enabled)
        }
    }

    private var well: some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Ink.well)
    }

    private func button(_ index: Int, _ zone: ZoneRect, in size: CGSize) -> some View {
        let width = max(zone.w * size.width - 4, 6)
        let height = max(zone.h * size.height - 4, 6)
        let number = min(22, max(9, min(width, height) * 0.5))
        return Button {
            press(.zone(index))
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: "\(index + 1)").font(.system(size: number, weight: .medium)).fixedSize()
                if let name = zone.name, height > 20 {
                    Text(name).font(.system(size: 12)).lineLimit(1)
                }
            }
            .foregroundStyle(Ink.zoneInk(index))
            .padding(.horizontal, min(10, width / 6))
            .padding(.vertical, min(7, height / 8))
            .frame(width: width, height: height, alignment: .bottomLeading)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Ink.zone(index)))
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .ringed(hovered == index || selection == .zone(index), radius: 6, colour: .white)
        .onHover { hovered = $0 ? index : hovered == index ? nil : hovered }
        .accessibilityLabel(Text(label(index)))
        .accessibilityFocused(spoken, equals: .zone(index))
        .offset(x: zone.x * size.width + 2, y: zone.y * size.height + 2)
    }

    private func label(_ index: Int) -> LocalizedStringResource {
        guard case .window(let app) = zones.front else { return .shortcutZone(index + 1) }
        return .menuSendToZone(app, index + 1)
    }
}

/// One zone set, as its shape. The one in use has its zones' colours.
struct StatusPanelSet: View {
    let set: StatusPanelContent.ZoneSet
    let press: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: press) {
            shape
                .frame(width: 36, height: 24)
                .padding(6)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(set.current ? Ink.selected : hovered ? Ink.control : .clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help(set.title)
        .accessibilityLabel(Text(set.title))
        .accessibilityAddTraits(set.current ? .isSelected : [])
    }

    @ViewBuilder private var shape: some View {
        if set.zones.isEmpty {
            Image(systemName: "arrow.left.and.line.vertical.and.arrow.right")
                .font(.system(size: 14))
                .foregroundStyle(set.current ? Ink.text : Ink.tertiary)
        } else {
            ZoneShape(zones: set.zones, coloured: set.current)
        }
    }
}

struct StatusPanelWorkspace: View {
    let workspace: StatusPanelContent.SavedWorkspace
    let press: () -> Void
    @State private var hovered = false

    var body: some View {
        let count = String(localized: .workspacesWindowCount(workspace.windows))
        Button(action: press) {
            HStack(spacing: 10) {
                Text(workspace.name).font(.system(size: 13)).truncationMode(.middle)
                Spacer(minLength: 0)
                Text(count).font(.system(size: 12)).muted().fixedSize()
            }
            .lineLimit(1)
            .padding(.horizontal, 8)
            .frame(maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(hovered ? Ink.control : .clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .accessibilityLabel(Text(.paletteLaunchWorkspace(workspace.name)))
        .accessibilityValue(Text(count))
    }
}

struct StatusPanelTile: View {
    let tile: StatusPanelContent.Tile
    let awake: StatusPanelContent.Awake
    /// The shortcut that does the same.
    let keys: [String]
    /// What keep-awake is doing, in a sentence.
    let status: String
    let press: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: press) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 15))
                    .foregroundStyle(tint)
                    .frame(height: 18)
                Text(title).font(.system(size: 12)).lineLimit(1)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(shape.fill(hovered ? Ink.selected : Ink.control))
            .overlay(shape.strokeBorder(Ink.edge))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help(help)
        .accessibilityLabel(Text(tile.action?.title ?? .paletteKeepAwake))
        .accessibilityValue(value)
        .accessibilityHint(tile == .awake && awake != .off ? status : "")
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: Ink.radius, style: .continuous) }

    private var icon: String {
        switch tile {
        case .capture: return "dot.viewfinder"
        case .text: return "text.viewfinder"
        case .ruler: return "ruler"
        case .awake: return "waveform.path.ecg"
        }
    }

    private var title: LocalizedStringResource {
        switch tile {
        case .capture: return .groupCapture
        case .text: return .menuText
        case .ruler: return .pageRuler
        // Waiting is worth a word: the switch is on and the Mac may sleep.
        case .awake: return awake == .held ? .menuOnHold : .menuAwake
        }
    }

    /// The icon alone is lit. The tile stays like the ones beside it.
    private var tint: Color {
        guard tile == .awake else { return Ink.text }
        switch awake {
        case .on: return Ink.lit
        case .held: return Ink.tertiary
        case .off: return Ink.text
        }
    }

    private var value: Text {
        guard tile == .awake else { return Text(verbatim: "") }
        switch awake {
        case .on: return Text(.menuOn)
        case .held: return Text(.menuOnHold)
        case .off: return Text(.menuOff)
        }
    }

    private var help: String {
        guard tile == .awake else {
            return ([tile.action.map { String(localized: $0.title) } ?? "", keys.joined()])
                .filter { !$0.isEmpty }.joined(separator: " ")
        }
        return awake == .off ? String(localized: .paletteKeepAwake) : String(localized: .menuTooltip(status))
    }
}
