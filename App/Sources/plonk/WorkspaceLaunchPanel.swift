import AppKit
import SwiftUI

// Shown while a workspace comes up: which apps are still on their way, which
// failed, and a way to stop the rest.

struct WorkspaceLaunchPanel: View {
    @ObservedObject var model: AppModel
    let onCancel: () -> Void
    let onClose: () -> Void

    private var finished: Bool { model.launchingWorkspace == nil }

    // Lives across openings, so it reads the glass setting itself rather than
    // keeping whatever it was first drawn with.
    var body: some View { content.glass(from: model) }

    private var content: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text(
                    String(
                        localized: model.launchingWorkspace.map { .launchLaunching($0) }
                            ?? .launchLaunched)
                )
                .font(.system(size: 14, weight: .medium))
                Spacer(minLength: 20)
                Button(
                    String(localized: finished ? LocalizedStringResource.launchClose : .commonCancel),
                    action: finished ? onClose : onCancel
                )
                .buttonStyle(.chip)
            }
            VStack(spacing: 0) {
                ForEach(Array(model.launchStatuses.enumerated()), id: \.element.id) { index, status in
                    if index > 0 { Hairline() }
                    row(status)
                }
            }
        }
        .padding(18)
        .frame(width: 340)
        .foregroundStyle(Ink.text)
        .modifier(LaunchPanelSurface())
    }

    private func row(_ status: LaunchStatus) -> some View {
        HStack(spacing: 9) {
            AppIcon(path: status.bundlePath, size: 20)
            VStack(alignment: .leading, spacing: 1) {
                Text(status.app).font(.system(size: 13)).lineLimit(1)
                if let detail = detail(for: status.state) {
                    Text(detail)
                        .font(.system(size: 12))
                        .foregroundStyle(status.isFailure ? Ink.error : Ink.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            indicator(status.state)
        }
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private func indicator(_ state: LaunchStatus.State) -> some View {
        switch state {
        case .pending, .launching, .waiting:
            ProgressView().controlSize(.small)
        case .placed:
            Image(systemName: "checkmark.circle.fill").foregroundStyle(Ink.accent)
        case .skipped:
            Image(systemName: "minus.circle.fill").muted()
        case .failed:
            Image(systemName: "xmark.circle.fill").foregroundStyle(Ink.error)
        }
    }

    private func detail(for state: LaunchStatus.State) -> String? {
        switch state {
        case .pending: return String(localized: .launchPending)
        case .launching: return String(localized: .launchOpening)
        case .waiting: return String(localized: .launchWaitingForWindow)
        case .placed: return nil
        case .skipped(let why): return why
        case .failed(let why): return why
        }
    }
}

private struct LaunchPanelSurface: ViewModifier {
    @Environment(\.glassOn) private var glassOn

    @ViewBuilder func body(content: Content) -> some View {
        if glassOn {
            content.glassSurface(radius: Ink.floatRadius)
        } else {
            content.background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        }
    }
}
