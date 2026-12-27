import SwiftUI

/// An action with no room for its name, which is on hover and read aloud.
struct IconButton: View {
    let symbol: String
    let label: LocalizedStringResource
    /// In use now, such as a preview that is up.
    var on = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14))
                .foregroundStyle(on ? Ink.accent : Ink.secondary)
                .frame(width: 28, height: 28)
                .contentShape([.interaction, .focusEffect], Rectangle())
        }
        .buttonStyle(.plain)
        .help(String(localized: label))
        .accessibilityLabel(Text(label))
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
