import SwiftUI

/// Text that has to be seen without asking for it: what is happening now, what
/// is missing, what failed. An explanation of a setting is not one of these;
/// that is a row's `detail`, behind the "?".
struct Notice: Equatable {
    enum Tone { case plain, warning, error }

    let text: String
    let tone: Tone

    static func info(_ text: LocalizedStringResource) -> Notice { Notice(text: String(localized: text), tone: .plain) }
    static func warning(_ text: LocalizedStringResource) -> Notice {
        Notice(text: String(localized: text), tone: .warning)
    }
    static func error(_ text: LocalizedStringResource) -> Notice { Notice(text: String(localized: text), tone: .error) }
}

/// A notice on a line of its own. Rows and sections draw theirs with this; use
/// it directly for one that belongs to the whole page.
struct NoticeText: View {
    let notice: Notice

    init(_ notice: Notice) { self.notice = notice }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            if notice.tone != .plain {
                Image(systemName: "exclamationmark.triangle").accessibilityHidden(true)
            }
            Text(notice.text)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
        .font(.system(size: 12))
        .foregroundStyle(colour)
    }

    private var colour: Color {
        switch notice.tone {
        case .plain: Ink.tertiary
        case .warning: Ink.warning
        case .error: Ink.error
        }
    }
}

/// A permission a page cannot work without, and the way to grant it.
struct PermissionNotice: View {
    let text: LocalizedStringResource
    let permission: LocalizedStringResource
    let grant: () -> Void

    static let accessibility = PermissionNotice(
        text: .workspacesGrantAccessibility, permission: .appAccessibility, grant: PrivacySettings.openAccessibility)
    static let screenRecording = PermissionNotice(
        text: .startRecordDetail, permission: .appScreenRecording, grant: PrivacySettings.openScreenRecording)

    var body: some View {
        HStack(spacing: 12) {
            NoticeText(.warning(text))
            Spacer(minLength: 0)
            Button(String(localized: .appGrant), action: grant)
                .buttonStyle(.chip)
                .accessibilityLabel(Text(.appGrantNamed(String(localized: permission))))
        }
    }
}
