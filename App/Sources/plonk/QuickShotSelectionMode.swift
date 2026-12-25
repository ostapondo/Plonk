enum QuickShotSelectionMode {
    case region
    case regionAndWindows
    case windows
    case screen

    init(mode: CaptureMode, afterCapture: ShotAfterCapture, returnsImage: Bool) {
        switch mode {
        case .region:
            self = returnsImage || afterCapture == .editor ? .region : .regionAndWindows
        case .window:
            self = returnsImage ? .windows : .regionAndWindows
        case .screen:
            self = .screen
        }
    }

    var allowsWindows: Bool { self == .windows || self == .regionAndWindows }
    var keepsRegion: Bool { self == .region || self == .regionAndWindows }
    var allowsRegion: Bool { self != .windows }
}
