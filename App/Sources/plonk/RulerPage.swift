import SwiftUI

// The Ruler page: the one button, a picture of what it draws, how it is worked
// and the single knob the measurement depends on.

struct RulerPage: View {
    @ObservedObject var model: AppModel

    private static let range =
        Double(EdgeDetector.toleranceRange.lowerBound)...Double(EdgeDetector.toleranceRange.upperBound)

    var body: some View {
        PageShell(title: .pageRuler, help: .rulerHelp) {
            Button(String(localized: .rulerMeasure)) { model.actions?.startRuler() }
                .buttonStyle(.chipProminent)
        } content: {
            if !model.screenRecordingGranted { PermissionNotice.screenRecording }
            RulerPreview(
                measurement: RulerSample.measurement(tolerance: model.config.rulerEdgeTolerance),
                tint: Color(nsColor: ZoneAppearance(model.config).tint))
            Columns {
                gestures
            } trailing: {
                SettingsSection(title: .rulerShortcut) {
                    ShortcutRows(model: model, actions: HotkeyAction.owned(by: "ruler"))
                }
                detection
            }
        }
    }

    private var gestures: some View {
        SettingsSection(title: .rulerHow) {
            gesture(.rulerHoverDoes) { Text(.rulerHover) }
            gesture(.rulerDragDoes) { Text(.rulerDrag) }
            gesture(.rulerClickDoes) { Text(.rulerClick) }
            gesture(.rulerSpaceDoes) { KeyCaps(parts: [String(localized: .rulerSpace)]) }
            gesture(.rulerEscDoes) { KeyCaps(parts: ["esc"]) }
        }
    }

    private func gesture<What: View>(
        _ does: LocalizedStringResource, @ViewBuilder what: () -> What
    ) -> some View {
        HStack(spacing: 12) {
            what().frame(minWidth: 64, alignment: .leading)
            Text(does).foregroundStyle(Ink.secondary)
        }
        .font(.system(size: 13))
        .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var detection: some View {
        SettingsSection(title: .rulerDetection, help: .rulerDetectionHelp) {
            // A count of grey levels, so no unit: "10 pt" would be a lie and
            // "10 %" a different one.
            MeasureRow(
                title: .rulerSensitivity, help: .rulerSensitivityHelp,
                range: Self.range, unit: .plain,
                value: Double(model.config.rulerEdgeTolerance)
            ) {
                model.actions?.update(\.rulerEdgeTolerance, to: Int($0))
            }
        }
    }
}
