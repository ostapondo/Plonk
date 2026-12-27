import Foundation

enum VoiceCommand: Equatable {
    case preset(Preset)
    case zone(Int)
    /// A zone reached by its name, kept so the HUD can say which name won.
    case namedZone(Int, String)
    case putBack
    case focus(WindowNavigator.Direction)
    /// The front window onto the next display, or the previous one.
    case throwToDisplay(next: Bool)
    /// The front window grown or shrunk by a step.
    case resize(larger: Bool)
    case cycleZone
    case showZones
    /// nil minutes means no limit — awake until it is turned off.
    case awake(minutes: Int?)
    case awakeOff
    case capture(CaptureMode)
    case launchWorkspace(String)

    /// What the HUD says when one of these runs, so the user can tell a local
    /// command from a sentence that went to the agent.
    var announcement: LocalizedStringResource {
        switch self {
        case .preset(let preset): return preset.title
        case .zone(let number): return .voiceAnnounceZone(number)
        case .namedZone(let number, let name): return .voiceAnnounceZoneNamed(number, name)
        case .putBack: return .voiceAnnouncePutBack
        case .focus(let direction): return .voiceAnnounceFocus(String(localized: direction.title))
        case .throwToDisplay(let next): return next ? .shortcutNextDisplay : .shortcutPreviousDisplay
        case .resize(let larger): return larger ? .shortcutLarger : .shortcutSmaller
        case .cycleZone: return .voiceAnnounceNextInZone
        case .showZones: return .voiceAnnounceZones
        case .awake(let minutes):
            guard let minutes else { return .voiceAnnounceKeepAwake }
            return minutes % 60 == 0 && minutes >= 60
                ? .voiceAnnounceAwakeHours(minutes / 60)
                : .voiceAnnounceAwakeMinutes(minutes)
        case .awakeOff: return .voiceAnnounceAwakeOff
        case .capture(let mode): return .voiceAnnounceScreenshot(String(localized: mode.title))
        case .launchWorkspace(let name): return .voiceAnnounceLaunch(name)
        }
    }
}
