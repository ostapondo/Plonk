import SwiftUI

extension Ink {
    static func shotEditorSurface(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 29 / 255, green: 31 / 255, blue: 30 / 255) : page(scheme)
    }

    static func shotEditorCanvas(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 36 / 255, green: 38 / 255, blue: 37 / 255) : card(scheme)
    }

    static func shotEditorTools(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 45 / 255, green: 48 / 255, blue: 46 / 255) : raised(scheme)
    }

    static func shotEditorButton(_ scheme: ColorScheme, enabled: Bool) -> Color {
        if scheme == .light { return Color.primary.opacity(enabled ? 0.08 : 0.04) }
        return enabled
            ? Color(red: 42 / 255, green: 43 / 255, blue: 42 / 255)
            : Color(red: 35 / 255, green: 37 / 255, blue: 36 / 255)
    }
}
