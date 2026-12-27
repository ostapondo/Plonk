import AppKit
import SwiftUI

// The first three minutes.
//
// An installed window manager that has never moved a window is indistinguishable
// from one that does not work, and the part people never find on their own is
// that an agent can drive this one. So the Home page opens with the steps —
// the two permissions, a first snap, an agent — and stops showing them once
// they are done.
//
// Both permissions say what they buy rather than what they are called. A dialog
// that asks for Accessibility explains nothing; "so Plonk can move another
// app's windows" is the same sentence a person would use, and the one that
// decides whether they press Allow. Underneath is the shorter list that matters
// more: everything Plonk never asks for at all.
//
// Each step latches: it stays ticked once it has happened, because an agent
// that quits is not a step the user has to do again. The card disappears on
// its own when every step is ticked, and can be dismissed before that.

/// Which of the three first steps are done, and what to say about the next one.
/// Pure, so the copy and the logic can be tested without a window.
struct GettingStarted: Equatable {
    struct Step: Identifiable, Equatable {
        let id: String
        let title: LocalizedStringResource
        let detail: LocalizedStringResource
        let done: Bool
    }

    var accessibilityGranted: Bool
    var screenRecordingGranted: Bool
    var snapped: Bool
    var agentConnected: Bool

    var steps: [Step] {
        [
            Step(
                id: "grant", title: .startGrant,
                detail: .startGrantDetail,
                done: accessibilityGranted),
            // Second, and never bundled with the first: it buys a different
            // half of the app, and it is asked for at a different moment.
            Step(
                id: "record", title: .startRecord,
                detail: .startRecordDetail,
                done: screenRecordingGranted),
            Step(
                id: "snap", title: .startSnap,
                detail: .startSnapDetail,
                done: snapped),
            Step(
                id: "agent", title: .startAgent,
                detail: .startAgentDetail,
                done: agentConnected),
        ]
    }

    var doneCount: Int { steps.filter(\.done).count }
    var isComplete: Bool { doneCount == steps.count }

    /// Dismissing hides it early; finishing hides it for good. Both are checked
    /// here rather than at the call site, so the two reasons stay in one place.
    static func isVisible(hidden: Bool, complete: Bool) -> Bool { !hidden && !complete }
}

struct GettingStartedCard: View {
    @ObservedObject var model: AppModel
    @State private var copied = false

    private static let connectCommand = "claude mcp add plonk -- npx -y plonk-mcp"

    private var guide: GettingStarted { model.gettingStarted }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            header
            ForEach(Array(guide.steps.enumerated()), id: \.element.id) { index, step in
                if index > 0 { Hairline() }
                row(step)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 6)
        .card()
    }

    /// Behind the "?" is the shorter list, and the one nobody else prints: what
    /// is never asked for. Two permissions is the whole of it, and this is what
    /// makes that number mean something.
    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            titleLine
            NoticeText(.info(.startNeverAskedShort))
        }
        .padding(.bottom, 4)
    }

    private var titleLine: some View {
        HStack(spacing: 8) {
            Text(.startTitle)
                .font(.system(size: 14, weight: .medium))
                .accessibilityAddTraits(.isHeader)
            Text(.startProgress(guide.doneCount, guide.steps.count))
                .font(.system(size: 12).monospacedDigit())
                .muted()
            HelpButton(subject: String(localized: .startTitle), topics: [HelpTopic(text: .startNeverAsked)])
            Spacer(minLength: 0)
            Button(String(localized: .startHide)) { model.actions?.update(\.gettingStartedHidden, to: true) }
                .buttonStyle(.textLink)
                .help(String(localized: .startHideHelp))
        }
    }

    private func row(_ step: GettingStarted.Step) -> some View {
        HStack(spacing: 12) {
            Image(systemName: step.done ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 15))
                .foregroundStyle(step.done ? Ink.accent : Ink.tertiary)
                .accessibilityLabel(Text(step.done ? .startDone : .startToDo))
            VStack(alignment: .leading, spacing: 2) {
                Text(step.title)
                    .font(.system(size: 13))
                    .foregroundStyle(step.done ? Ink.tertiary : Ink.text)
                if !step.done {
                    Text(step.detail)
                        .font(.system(size: 12))
                        .foregroundStyle(Ink.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            if !step.done { action(for: step).buttonStyle(.chip) }
        }
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private func action(for step: GettingStarted.Step) -> some View {
        switch step.id {
        case "grant":
            Button(String(localized: .appGrant), action: PrivacySettings.openAccessibility)
                .accessibilityLabel(Text(step.title))
        case "record":
            Button(String(localized: .appGrant), action: PrivacySettings.openScreenRecording)
                .accessibilityLabel(Text(step.title))
        case "snap":
            Button(String(localized: .zonesShowZones)) { model.actions?.flashZones() }
        default:
            HStack(spacing: 12) {
                Button(String(localized: .startHow)) { model.selectedPage = "ai" }
                    .buttonStyle(.textLink)
                Button(String(localized: copied ? LocalizedStringResource.startCopied : .startCopyCommand)) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(Self.connectCommand, forType: .string)
                    copied = true
                }
                .help(Self.connectCommand)
            }
        }
    }
}
