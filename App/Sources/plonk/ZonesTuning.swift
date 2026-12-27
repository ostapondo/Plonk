import SwiftUI

// How the zones behave: the ways a window gets into one by hand, how the
// overlay is drawn, what happens to windows by itself, and the apps with rules
// of their own.

struct ZonesTuning: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Columns {
            dragging
            look
        } trailing: {
            windows
            rules
        }
    }

    // MARK: - Dragging

    private var dragging: some View {
        SettingsSection(title: .zonesDragging, help: .zonesDraggingHelp) {
            ToggleRow(
                title: .zonesDragToSnap,
                detail: .zonesDragToSnapDetail,
                isOn: model.binding(\.dragSnapEnabled))
            SelectRow(
                title: .zonesShowZones,
                selection: model.binding(\.zonesRequireShift),
                options: [.init(.zonesWhileDragging, false), .init(.zonesWithTheModifier, true)])
            ModifierRow(
                title: .zonesModifier, selection: model.binding(\.zonesModifier), options: [.shift, .option, .control])
            ToggleRow(
                title: .zonesShakeToSnap,
                detail: .zonesShakeToSnapDetail,
                isOn: model.binding(\.shakeToSnap))
            MeasureRow(
                title: .zonesEdgeSpanning, help: .zonesEdgeSpanningHelp,
                range: 0...Config.edgeSpanLimit,
                value: model.config.zoneEdgeSpanPoints
            ) {
                model.actions?.update(\.zoneEdgeSpanPoints, to: $0)
            }
            ToggleRow(
                title: .zonesGrabAnywhere,
                detail: .zonesGrabAnywhereDetail,
                isOn: model.binding(\.grabMoveEnabled))
            // Off means gone rather than greyed: three settings for something
            // the app is not doing are in the way of the one that turns it on.
            if model.config.grabMoveEnabled {
                ModifierRow(
                    title: .zonesHold, selection: model.binding(\.grabMoveModifier),
                    options: [.option, .command, .control])
                ToggleRow(
                    title: .zonesRightDragResizes,
                    detail: .zonesRightDragResizesDetail,
                    isOn: model.binding(\.grabMoveResize))
                ToggleRow(
                    title: .zonesShowSizeWhileDragging,
                    isOn: model.binding(\.grabMoveShowGeometry))
            }
        }
    }

    // MARK: - Look

    private var look: some View {
        SettingsSection(title: .zonesOverlay) {
            MeasureRow(
                title: .zonesOpacity, range: Config.opacityRange, unit: .percent,
                value: model.config.zoneOpacity
            ) {
                model.actions?.update(\.zoneOpacity, to: $0)
            }
            colour
            ToggleRow(
                title: .zonesNumberTheZones,
                isOn: model.binding(\.zoneNumbersVisible))
            ToggleRow(
                title: .zonesEveryMonitor,
                detail: .zonesEveryMonitorDetail,
                isOn: model.binding(\.zonesOnAllMonitors))
        }
    }

    /// What the overlay draws in: the colour set here, the accent once one is
    /// chosen, and otherwise each zone in its own.
    private var colour: some View {
        let accent = ZoneAppearance.color(fromHex: model.config.appearance.accentHex)
        return ColorRow(
            title: .zonesColour,
            fallback: accent ?? Ink.zoneTint(0),
            several: accent == nil ? (0..<6).map(Ink.zoneTint) : [],
            following: accent == nil ? .zonesColourByNumber : .zonesColourFollowsAccent,
            custom: .zonesColourCustom,
            clearTitle: accent == nil ? .zonesUseZoneColors : .zonesUseTheAccent,
            hex: model.config.zoneColorHex
        ) {
            model.actions?.update(\.zoneColorHex, to: $0)
        }
    }

    // MARK: - Windows

    private var windows: some View {
        SettingsSection(title: .zonesWindows) {
            MeasureRow(
                title: .zonesGap, help: .zonesGapHelp,
                range: 0...Config.gapLimit, value: model.config.zoneGap
            ) {
                model.actions?.update(\.zoneGap, to: $0)
            }
            ToggleRow(
                title: .zonesPlaceNewWindows,
                detail: .zonesPlaceNewWindowsDetail,
                isOn: model.binding(\.placeNewWindows))
            ToggleRow(
                title: .zonesAutoFill,
                detail: .zonesAutoFillDetail,
                isOn: model.binding(\.autoFillZones))
            ToggleRow(
                title: .zonesRestoreOnDisplayChange,
                detail: .zonesRestoreOnDisplayChangeDetail,
                isOn: model.binding(\.restoreZonesOnScreenChange))
            // Widens the switch above; with that one off there is nothing
            // to widen, so this one is put away rather than left dead.
            if model.config.restoreZonesOnScreenChange {
                ToggleRow(
                    title: .zonesRestoreEveryWindow,
                    detail: .zonesRestoreEveryWindowDetail,
                    isOn: model.binding(\.restoreEveryWindowOnScreenChange))
            }
        }
    }

    // MARK: - App rules

    private var rules: some View {
        SettingsSection(title: .zonesAppRules) {
            AppRuleList(model: model)
            ExcludedApps(model: model)
        }
    }
}

/// Which key to hold, by its glyph. The names are for VoiceOver, which reads a
/// bare arrow as an arrow.
private struct ModifierRow: View {
    enum Key: String {
        case shift, option, command, control

        var glyph: LocalizedStringResource {
            switch self {
            case .shift: "⇧"
            case .option: "⌥"
            case .command: "⌘"
            case .control: "⌃"
            }
        }

        var name: LocalizedStringResource {
            switch self {
            case .shift: .zonesModifierShift
            case .option: .zonesModifierOption
            case .command: .zonesModifierCommand
            case .control: .zonesModifierControl
            }
        }
    }

    let title: LocalizedStringResource
    @Binding var selection: String
    let options: [Key]

    var body: some View {
        SettingRow(title: title) {
            SegmentedChoice(title: title, selection: $selection, options: options.map { ($0.glyph, $0.rawValue) })
                .accessibilityRepresentation {
                    Picker(String(localized: title), selection: $selection) {
                        ForEach(options, id: \.self) { Text($0.name).tag($0.rawValue) }
                    }
                    .pickerStyle(.radioGroup)
                }
        }
    }
}
