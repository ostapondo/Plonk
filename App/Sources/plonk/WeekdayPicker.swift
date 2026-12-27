import SwiftUI

/// The days of a week, any number of them chosen. Works in Calendar's weekday
/// numbers, 1 for Sunday.
struct WeekdayPicker: View {
    let title: LocalizedStringResource
    @Binding var days: Set<Int>

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Self.week(startingOn: Calendar.current.firstWeekday), id: \.self) { day in
                let selected = days.contains(day)
                Button {
                    if selected { days.remove(day) } else { days.insert(day) }
                } label: {
                    Text(Calendar.current.shortWeekdaySymbols[day - 1])
                        .font(.system(size: 12))
                        .lineLimit(1)
                        .foregroundStyle(selected ? Ink.onProminent : Ink.secondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 28)
                        .background(shape.fill(selected ? Ink.prominent : Ink.control))
                        .contentShape([.interaction, .focusEffect], shape)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Calendar.current.weekdaySymbols[day - 1])
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(title))
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 8, style: .continuous) }

    /// The numbers in the order a locale writes the week, which starts on
    /// Monday in most of the world and on Sunday in some of it.
    static func week(startingOn first: Int) -> [Int] {
        (0..<7).map { (first - 1 + $0) % 7 + 1 }
    }
}
