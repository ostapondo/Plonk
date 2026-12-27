import SwiftUI

/// Something that stops the app doing its job, and the way to put it right.
struct AppWarning: Identifiable {
    let id: String
    let title: LocalizedStringResource
    /// What happened, where the title alone does not say.
    var detail: String?
    var fix: (() -> Void)?
}

extension AppModel {
    /// Empty when `allPermissionsGranted`, which is most days: a row of green
    /// ticks teaches people to stop reading the place where this appears.
    var warnings: [AppWarning] {
        var found: [AppWarning] = []
        if !accessibilityGranted {
            found.append(
                AppWarning(id: "accessibility", title: .appAccessibility, fix: PrivacySettings.openAccessibility))
        }
        if !screenRecordingGranted {
            found.append(
                AppWarning(id: "screen", title: .appScreenRecording, fix: PrivacySettings.openScreenRecording))
        }
        if let apiWarning { found.append(AppWarning(id: "api", title: .aiLocalApi, detail: apiWarning)) }
        return found
    }
}

/// The warnings at the foot of the sidebar, spelled out where there is room and
/// behind one marked icon in the rail.
struct SidebarWarnings: View {
    let warnings: [AppWarning]
    let rail: Bool
    @State private var shown = false

    var body: some View {
        if !warnings.isEmpty {
            if rail {
                SidebarRow(
                    title: String(localized: .appNeedsAttention), icon: "exclamationmark.triangle",
                    badgeDetail: warnings.map { String(localized: $0.title) }
                        .joined(separator: String(localized: .commonSeparator)),
                    tint: Ink.warning, rail: true
                ) { shown.toggle() }
                .popover(isPresented: $shown, arrowEdge: .trailing) {
                    list.padding(14).frame(width: 260)
                }
            } else {
                list.padding(.horizontal, 10).padding(.vertical, 8)
            }
        }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(warnings) { warning in
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        NoticeText(.warning(warning.title))
                        Spacer(minLength: 0)
                        if let fix = warning.fix {
                            Button(String(localized: .appGrant), action: fix)
                                .buttonStyle(.chipCompact)
                                .accessibilityLabel(Text(.appGrantNamed(String(localized: warning.title))))
                        }
                    }
                    if let detail = warning.detail {
                        Text(detail)
                            .font(.system(size: 11))
                            .foregroundStyle(Ink.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                    }
                }
            }
        }
    }
}
