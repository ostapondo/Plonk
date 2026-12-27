import SwiftUI

extension Ink {
    static func shotEditorSurface(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 29 / 255, green: 31 / 255, blue: 30 / 255)
            : Color(red: 0.925, green: 0.931, blue: 0.922)
    }

    static func shotEditorCanvas(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 36 / 255, green: 38 / 255, blue: 37 / 255)
            : Color(red: 0.989, green: 0.991, blue: 0.984)
    }

    static func shotEditorTools(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 45 / 255, green: 48 / 255, blue: 46 / 255)
            : Color(red: 0.945, green: 0.952, blue: 0.939)
    }

    static func shotEditorButton(_ scheme: ColorScheme, enabled: Bool) -> Color {
        if scheme == .light { return Color.primary.opacity(enabled ? 0.08 : 0.04) }
        return enabled
            ? Color(red: 42 / 255, green: 43 / 255, blue: 42 / 255)
            : Color(red: 35 / 255, green: 37 / 255, blue: 36 / 255)
    }
}
