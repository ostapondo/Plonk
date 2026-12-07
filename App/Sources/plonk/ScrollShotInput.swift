import AppKit

struct ScrollShotInput {
    enum Route: Equatable { case pass, block, openModeMenu }

    private static let automaticTag: Int64 = 0x706c_6f6e_6b01
    static let mask = [
        CGEventType.scrollWheel,
        .leftMouseDown, .leftMouseDragged, .leftMouseUp,
        .rightMouseDown, .rightMouseDragged, .rightMouseUp,
        .otherMouseDown, .otherMouseDragged, .otherMouseUp,
    ].reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }

    let region: CGRect
    let controls: CGRect
    private var pressingControls = false

    init(region: CGRect, controls: CGRect) {
        self.region = region
        self.controls = controls
    }

    var automaticPoint: CGPoint? {
        let center = CGPoint(x: region.midX, y: region.midY)
        guard controls.contains(center) else { return center }
        return [
            CGPoint(x: controls.minX - 1, y: center.y),
            CGPoint(x: controls.maxX + 1, y: center.y),
            CGPoint(x: center.x, y: controls.minY - 1),
            CGPoint(x: center.x, y: controls.maxY + 1),
        ].first { region.contains($0) }
    }

    mutating func route(_ type: CGEventType, _ event: CGEvent, progress: ScrollShotProgress,
                        menuIsOpen: Bool) -> Route {
        let point = event.location
        if type == .scrollWheel,
           event.getIntegerValueField(.eventSourceUserData) == Self.automaticTag {
            return !menuIsOpen && progress.canPostAutomatically ? .pass : .block
        }
        if menuIsOpen { return .pass }
        switch type {
        case .scrollWheel:
            guard progress.canPassManualScroll, region.contains(point), !controls.contains(point),
                  let wheel = NSEvent(cgEvent: event),
                  wheel.scrollingDeltaY != 0 || wheel.scrollingDeltaX == 0 else { return .block }
            return .pass
        case .leftMouseDown:
            pressingControls = controls.contains(point)
            return pressingControls ? .pass : .block
        case .leftMouseDragged:
            return pressingControls ? .pass : .block
        case .leftMouseUp:
            defer { pressingControls = false }
            return pressingControls ? .pass : .block
        case .rightMouseDown:
            return progress.canOpenModeMenu && region.contains(point) ? .openModeMenu : .block
        default:
            return .block
        }
    }

    static func automaticWheel(delta: Int, at point: CGPoint, source: CGEventSource?) -> CGEvent? {
        guard delta > 0,
              let event = CGEvent(scrollWheelEvent2Source: source, units: .pixel,
                                  wheelCount: 1, wheel1: -Int32(clamping: delta), wheel2: 0, wheel3: 0)
        else { return nil }
        event.location = point
        event.setIntegerValueField(.eventSourceUserData, value: automaticTag)
        event.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
        event.setIntegerValueField(.scrollWheelEventScrollPhase, value: 0)
        event.setIntegerValueField(.scrollWheelEventMomentumPhase, value: 0)
        return event
    }
}
