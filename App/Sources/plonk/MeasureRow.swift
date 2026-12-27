import SwiftUI

struct MeasureRow: View {
    enum Unit {
        case points, percent, milliseconds, plain

        var suffix: LocalizedStringResource? {
            switch self {
            case .points: return .commonPoints
            case .percent: return .commonPercent
            case .milliseconds: return .commonMilliseconds
            case .plain: return nil
            }
        }

        private var scale: Int {
            switch self {
            case .percent: return 100
            case .milliseconds: return 1000
            case .points, .plain: return 1
            }
        }

        func reading(_ stored: Double) -> Decimal {
            let exact = Decimal(string: String(stored), locale: Locale(identifier: "en_US_POSIX")) ?? Decimal(stored)
            return exact * Decimal(scale)
        }

        func stored(_ reading: Decimal) -> Double {
            NSDecimalNumber(decimal: reading).doubleValue / Double(scale)
        }
    }

    let title: LocalizedStringResource
    let help: LocalizedStringResource?
    let unit: Unit
    let value: Double
    let commit: (Double) -> Void
    private let shown: ClosedRange<Int>
    @StateObject private var edit: SettingsNumberEdit

    init(
        title: LocalizedStringResource, help: LocalizedStringResource? = nil,
        range: ClosedRange<Double>, unit: Unit = .points, value: Double,
        commit: @escaping (Double) -> Void
    ) {
        self.title = title
        self.help = help
        self.unit = unit
        self.value = value
        self.commit = commit
        let minimum = NSDecimalNumber(decimal: unit.reading(range.lowerBound)).intValue
        let maximum = NSDecimalNumber(decimal: unit.reading(range.upperBound)).intValue
        shown = minimum...maximum
        _edit = StateObject(
            wrappedValue: SettingsNumberEdit(
                NumberInputDraft(
                    value: unit.reading(value), minimum: Decimal(minimum), maximum: Decimal(maximum),
                    emptyValue: Decimal(minimum)
                )))
    }

    var body: some View {
        // The title keeps its line; in a narrow column the slider is shorter.
        ViewThatFits(in: .horizontal) {
            row(slider: 110)
            row(slider: 52)
        }
    }

    private func row(slider: CGFloat) -> some View {
        SettingRow(title: title, detail: help) {
            HStack(alignment: .top, spacing: 12) {
                MeasureSlider(
                    title: title, range: shown,
                    value: NSDecimalNumber(decimal: edit.draft.value).intValue,
                    willClick: edit.discardTextEdit,
                    begin: edit.beginSliderTracking,
                    move: { edit.previewSliderReading(Decimal($0)) },
                    end: { edit.endSliderTracking(Decimal($0), commit: save) }
                )
                .frame(width: slider, height: 22)
                SettingsNumberInput(
                    title: title, edit: edit, value: unit.reading(value), unit: unit.suffix,
                    allowsStepping: true, commit: save
                )
                // The same width whatever the unit, so the sliders of a section
                // line up.
                .frame(minWidth: 64, alignment: .trailing)
            }
        }
    }

    private func save(_ reading: Decimal) { commit(unit.stored(reading)) }
}
