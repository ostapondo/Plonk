import Foundation

enum CaptureMode: String {
    case region
    case window
    case screen

    /// Read out loud rather than sent over the API, which uses `rawValue`.
    var title: LocalizedStringResource {
        switch self {
        case .region: return .captureRegion
        case .window: return .captureWindow
        case .screen: return .captureScreen
        }
    }
}
