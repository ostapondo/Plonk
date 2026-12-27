import SwiftUI

/// What stops Plonk doing its job, at the top of the page people land on, each
/// with what it costs and the way to put it right. Nothing at all on a Mac
/// where everything works.
struct HomeAttention: View {
    @ObservedObject var model: AppModel

    /// The permissions to ask for here. None while the getting started card is
    /// up, because granting them is its first two steps.
    static func permissions(in warnings: [AppWarning], guideVisible: Bool) -> [AppWarning] {
        guideVisible ? [] : warnings.filter { $0.fix != nil }
    }

    private static func permissions(for model: AppModel) -> [AppWarning] {
        permissions(in: model.warnings, guideVisible: model.showsGettingStarted)
    }

    static func isNeeded(_ model: AppModel) -> Bool {
        model.configWarning != nil || !permissions(for: model).isEmpty
    }

    var body: some View {
        if Self.isNeeded(model) {
            let permissions = Self.permissions(for: model)
            VStack(spacing: 0) {
                if let warning = model.configWarning {
                    NoticeText(Notice(text: warning, tone: .warning))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 10)
                    if !permissions.isEmpty { Hairline() }
                }
                ForEach(Array(permissions.enumerated()), id: \.element.id) { index, warning in
                    if index > 0 { Hairline() }
                    row(warning)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 4)
            .card()
        }
    }

    private func row(_ warning: AppWarning) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .foregroundStyle(Ink.warning)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(warning.title)
                Text(warning.id == "accessibility" ? .startGrantDetail : .startRecordDetail)
                    .font(.system(size: 12))
                    .foregroundStyle(Ink.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if let fix = warning.fix {
                Button(String(localized: .appGrant), action: fix)
                    .buttonStyle(.chip)
                    .accessibilityLabel(Text(.appGrantNamed(String(localized: warning.title))))
            }
        }
        .font(.system(size: 13))
        .padding(.vertical, 10)
    }
}

extension AppModel {
    var showsGettingStarted: Bool {
        GettingStarted.isVisible(hidden: config.gettingStartedHidden, complete: gettingStarted.isComplete)
    }
}
