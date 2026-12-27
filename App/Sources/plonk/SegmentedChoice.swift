import SwiftUI

/// A few short options, all visible at once. In a settings row use
/// `SegmentedRow`, which falls back to a menu where they do not fit.
///
///     SegmentedChoice(title: .zonesModifier, selection: $key, options: [(.zonesModifierShift, "shift")])
struct SegmentedChoice<Tag: Hashable>: View {
    let title: LocalizedStringResource
    @Binding var selection: Tag
    let options: [(label: LocalizedStringResource, tag: Tag)]
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.tag) { option in
                let chosen = selection == option.tag
                Button {
                    selection = option.tag
                } label: {
                    Text(option.label)
                        .font(.system(size: 13))
                        .foregroundStyle(chosen ? Ink.text : Ink.secondary)
                        .fixedSize()
                        .padding(.horizontal, 12)
                        .frame(height: 24)
                        .background(Capsule(style: .circular).fill(chosen ? Ink.selected : .clear))
                        .contentShape([.interaction, .focusEffect], Capsule(style: .circular))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .glassCapsule(.field)
        .opacity(enabled ? 1 : 0.4)
        .accessibilityRepresentation {
            Picker(String(localized: title), selection: $selection) {
                ForEach(options, id: \.tag) { Text($0.label).tag($0.tag) }
            }
            .pickerStyle(.radioGroup)
        }
    }
}
