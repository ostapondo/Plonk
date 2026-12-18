import SwiftUI

struct ShotEditorOutputButton: View {
    let title: LocalizedStringResource
    var prominent = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 12)
        }
        .buttonStyle(ShotEditorButtonStyle(prominent: prominent))
    }
}
