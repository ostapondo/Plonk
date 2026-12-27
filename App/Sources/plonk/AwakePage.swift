import SwiftUI

// Pulse: hold the Mac up, say whether that also means holding your chat status
// at available, and say what starts a session without being asked.
//
// The three automatic triggers sit in one section with a switch each, because
// they are one question — what starts this without me — and any of them
// answering yes is enough.

struct AwakePage: View {
    @ObservedObject var model: AppModel

    var body: some View {
        PageShell(title: .pageAwake) {
            Columns {
                now
                power
            } trailing: {
                starts
            }
        }
    }

    // MARK: - Now

    private var now: some View {
        SettingsSection(title: .awakeNow, help: .awakeSubtitle) {
            ToggleRow(
                title: .awakeKeepNow,
                notice: status,
                isOn: model.binding(\.awakeHeld, set: { $0.setAwake($1) }))
            ToggleRow(
                title: .awakeAvailable,
                detail: .awakeAvailableHelp,
                isOn: model.binding(\.awakeAvailable))
            // Only when the level that needs the grant is on: Accessibility
            // buys the assertion nothing, so asking for it before then would be
            // a demand for a permission the page does not use.
            if model.config.awakeAvailable && !model.awakeTrusted {
                SettingBlock {
                    NoticeText(.warning(.awakeNeedsAccessibility))
                    Button(String(localized: .awakeOpenSettings)) { PrivacySettings.openAccessibility() }
                        .buttonStyle(.chipCompact)
                }
            }
            SelectRow(
                title: .awakeTurnOffAfter, selection: model.binding(\.awakeTimeoutMinutes),
                options: [
                    SelectOption(.awakeNever, 0), SelectOption(.awakeAfter15Minutes, 15),
                    SelectOption(.awakeAfter30Minutes, 30), SelectOption(.awakeAfter1Hour, 60),
                    SelectOption(.awakeAfter2Hours, 120), SelectOption(.awakeAfter4Hours, 240),
                    SelectOption(.awakeAfter8Hours, 480),
                ])
        }
    }

    /// The toggle says what was asked for; this says what is actually
    /// happening, which is not the same thing on battery, without
    /// Accessibility, or when the schedule is what turned it on.
    private var status: Notice? {
        model.awakeOn || model.awakeHeld ? .info(model.awakeStatus) : nil
    }

    // MARK: - Power

    private var power: some View {
        SettingsSection(title: .awakePower) {
            ToggleRow(
                title: .awakeKeepDisplayOn,
                detail: .awakeKeepDisplayOnHelp,
                isOn: model.binding(\.awakeKeepDisplayOn))
            ToggleRow(
                title: .awakeAllowOnBattery,
                detail: .awakeAllowOnBatteryHelp,
                isOn: model.binding(\.awakeAllowOnBattery))
            if model.hasLid {
                // The two facts worth knowing before pressing it are on the
                // page, not behind the "?".
                ToggleRow(
                    title: .awakeLidClosed,
                    detail: .awakeLidClosedHelp,
                    notice: .info(.awakeLidClosedShort),
                    isOn: model.binding(\.awakeLidClosed))
            }
        }
    }

    // MARK: - Starts by itself

    private var starts: some View {
        SettingsSection(title: .awakeStarts, help: .awakeStartsHelp) {
            ToggleRow(
                title: .awakeOnASchedule,
                detail: .awakeOnAScheduleHelp,
                isOn: model.binding(\.awakeSchedule.enabled))
            if model.config.awakeSchedule.enabled {
                clock(.awakeFrom, \.awakeSchedule.start, notice: emptyWindow)
                clock(.awakeTo, \.awakeSchedule.end)
                WeekdayPicker(title: .awakeDays, days: model.binding(\.awakeSchedule.days))
                    .padding(.vertical, 8)
            }
            ToggleRow(
                title: .awakeWhileAppOpen,
                detail: .awakeAppsHelp,
                isOn: model.binding(\.awakeAppsEnabled))
            if model.config.awakeAppsEnabled { AwakeApps(model: model) }
            ToggleRow(
                title: .awakeAutoWhileCharging,
                detail: .awakeAutoWhileChargingHelp,
                isOn: model.binding(\.awakeAutoWhileCharging))
        }
    }

    private func clock(
        _ title: LocalizedStringResource, _ minutes: WritableKeyPath<Config, Int>, notice: Notice? = nil
    ) -> some View {
        SettingRow(title: title, notice: notice) {
            DatePicker(String(localized: title), selection: time(minutes), displayedComponents: .hourAndMinute)
                .labelsHidden()
                .fixedSize()
        }
    }

    /// Two equal times describe no window at all rather than a whole day, so
    /// say so on the row instead of silently doing nothing.
    private var emptyWindow: Notice? {
        model.config.awakeSchedule.start == model.config.awakeSchedule.end ? .warning(.awakeSameTimeHelp) : nil
    }

    /// The schedule stores minutes from midnight, because it repeats and a date
    /// does not. DatePicker wants a Date, so one is built on today and only its
    /// time of day is read back.
    private func time(_ keyPath: WritableKeyPath<Config, Int>) -> Binding<Date> {
        Binding(
            get: {
                let minutes = model.config[keyPath: keyPath]
                return Calendar.current.date(
                    bySettingHour: minutes / 60,
                    minute: minutes % 60,
                    second: 0,
                    of: Date()) ?? Date()
            },
            set: { date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                model.actions?.update(keyPath, to: (parts.hour ?? 0) * 60 + (parts.minute ?? 0))
            }
        )
    }
}
