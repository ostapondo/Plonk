import AppKit
import SwiftUI

/// The sets a screen can be on, one press each. The ones that do not fit go
/// into a menu, never the one in use.
struct ZoneSetStrip: View {
    @ObservedObject var model: AppModel
    let screen: Int

    private let height: CGFloat = 36
    private let spacing: CGFloat = 2
    private let picture = CGSize(width: 27, height: 18)

    /// Every set, then edge snapping, which config stores as the empty name.
    private var choices: [String] { model.zoneSetNames + [""] }
    private var active: String { model.assignedZoneSet(onScreen: screen) }

    var body: some View {
        // Measured here rather than tried out one arrangement after another:
        // the labels are plain text, so their widths can be asked for.
        GeometryReader { geo in
            let shown = visible(in: geo.size.width)
            HStack(spacing: spacing) {
                ForEach(shown, id: \.self) { chip(choices[$0]) }
                if shown.count < choices.count {
                    more(choices.indices.filter { !shown.contains($0) }.map { choices[$0] })
                }
                Button(String(localized: .zoneSetNewSet)) { model.makeZoneSet(onScreen: screen) }
                    .buttonStyle(SetButtonStyle())
            }
            .fixedSize()
        }
        .frame(height: height)
        // The drawings line up with the page; the highlight reaches past it.
        .padding(.horizontal, -8)
        .accessibilityElement(children: .contain)
    }

    private func visible(in width: CGFloat) -> [Int] {
        let widths = choices.map { name in
            let drawing = name.isEmpty ? 0 : picture.width + 6
            return nameWidth(name) + drawing + 2 * SetButtonStyle.padding
        }
        func label(_ text: LocalizedStringResource) -> CGFloat {
            Self.width(of: String(localized: text)) + 2 * SetButtonStyle.padding
        }
        return ZoneDrawing.visible(
            widths, active: choices.firstIndex(of: active),
            available: width - label(.zoneSetNewSet) - spacing,
            menu: label(.zoneSetMoreSets) + 18, spacing: spacing)
    }

    /// A name is the user's own and can be any length; past this it is cut.
    private func nameWidth(_ name: String) -> CGFloat {
        min(Self.width(of: model.displayName(forZoneSet: name)), 160)
    }

    private static func width(of text: String) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: SetButtonStyle.size)]).width.rounded(
            .up)
    }

    private func chip(_ name: String) -> some View {
        let chosen = name == active
        return Button {
            model.actions?.assignZoneSet(name, toScreen: screen)
        } label: {
            HStack(spacing: 6) {
                if !name.isEmpty {
                    ZoneShape(zones: model.zoneSets[name] ?? [], coloured: chosen)
                        .frame(width: picture.width, height: picture.height)
                }
                Text(model.displayName(forZoneSet: name)).frame(width: nameWidth(name), alignment: .leading)
            }
        }
        .buttonStyle(SetButtonStyle(chosen: chosen))
        .help(model.displayName(forZoneSet: name))
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    private func more(_ names: [String]) -> some View {
        Menu {
            ForEach(names, id: \.self) { name in
                Button(model.displayName(forZoneSet: name)) { model.actions?.assignZoneSet(name, toScreen: screen) }
            }
        } label: {
            HStack(spacing: 8) {
                Text(.zoneSetMoreSets)
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .medium))
            }
        }
        .menuStyle(.button)
        .buttonStyle(SetButtonStyle())
        .menuIndicator(.hidden)
        .fixedSize()
    }
}

/// The screen and its set as two menus, for a window with no room for the
/// cards and the strip.
struct ZoneSetMenus: View {
    @ObservedObject var model: AppModel
    @Binding var screen: Int

    var body: some View {
        FlowLayout {
            if model.screenCount > 1 {
                SelectMenu(
                    title: .rulesScreen, selection: $screen,
                    options: (0..<model.screenCount).map { SelectOption(verbatim: model.screenName($0), $0) })
            }
            sets
        }
    }

    private var active: String { model.assignedZoneSet(onScreen: screen) }

    private var sets: some View {
        Menu {
            ForEach(model.zoneSetNames, id: \.self, content: choice)
            choice("")
            Divider()
            Button(String(localized: .zoneSetNewSet)) { model.makeZoneSet(onScreen: screen) }
        } label: {
            Text(model.displayName(forZoneSet: active))
        }
        .menuStyle(.button)
        .buttonStyle(SelectButtonStyle())
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel(Text(.zoneSetTitle))
        .accessibilityValue(model.displayName(forZoneSet: active))
    }

    private func choice(_ name: String) -> some View {
        Toggle(
            model.displayName(forZoneSet: name),
            isOn: Binding(
                get: { name == active },
                set: { _ in model.actions?.assignZoneSet(name, toScreen: screen) }))
    }
}

/// One entry of the strip: a quiet label, lifted while it is the one in use.
private struct SetButtonStyle: ButtonStyle {
    static let padding: CGFloat = 7
    static let size: CGFloat = 12
    var chosen = false

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        configuration.label
            .font(.system(size: Self.size))
            .lineLimit(1)
            .foregroundStyle(chosen ? Ink.text : Ink.secondary)
            .padding(.horizontal, Self.padding)
            .frame(height: 36)
            .background(shape.fill(chosen ? Ink.selected : .clear))
            .contentShape([.interaction, .focusEffect], shape)
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

extension AppModel {
    /// Opens the editor on a set that covers the whole screen, to be cut up.
    fileprivate func makeZoneSet(onScreen screen: Int) {
        let name = freeZoneSetName(base: String(localized: .zoneSetDefaultName))
        actions?.editZoneSet(name, seed: [ZoneRect(0, 0, 1, 1)], onScreen: screen)
    }
}
