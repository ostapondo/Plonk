import SwiftUI

/// A quiet action beside the one that matters: underlined words, no capsule.
struct HomeLinkStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13))
            .foregroundStyle(Ink.text)
            .underline()
            .lineLimit(1)
            .fixedSize()
            .frame(minHeight: 28)
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(Rectangle())
    }
}

extension ButtonStyle where Self == HomeLinkStyle {
    static var homeLink: HomeLinkStyle { HomeLinkStyle() }
}
