import AppKit
import ApplicationServices

// The moves that act on whatever is in front, rather than on a window an agent
// named: drop it into a numbered zone, put it back where it was, step focus to
// the neighbour, or cycle between the windows sharing a zone.
//
// All of them respect the exclusion list, because all of them fire from a key
// the user may hit while a game or a remote desktop has focus.

final class WindowCommands {
    private let windows: WindowManager
    private let memory: SnapMemory

    var zonesForScreen: ((Int) -> [ZoneRect])?
    var isExcluded: ((NSRunningApplication) -> Bool)?
    var announce: ((String) -> Void)?
    /// Empty space left around a snapped window, in points.
    /// The gap for a screen: that of the set it wears.
    var zoneGap: ((Int) -> CGFloat)?
    /// Whether pressing a half's key again steps its width; see Preset.next.
    var cyclesHalves = true

    init(windows: WindowManager, memory: SnapMemory) {
        self.windows = windows
        self.memory = memory
    }

    /// Take the settings as they now stand.
    func apply(_ config: Config) {
        cyclesHalves = config.presetsCycleOnRepeat
    }

    /// The frontmost window, unless its app is excluded or there is none.
    private func focused() -> (app: NSRunningApplication, window: AXUIElement, frame: CGRect)? {
        guard windows.isTrusted,
            let app = NSWorkspace.shared.frontmostApplication,
            isExcluded?(app) != true,
            let window = windows.focusedWindow(of: app),
            let frame = windows.frame(ofWindow: window)
        else { return nil }
        return (app, window, frame)
    }

    /// The screen the front window is on, the one a numbered zone lands on;
    /// nil when there is nothing in front that a command would act on. Read
    /// off the frame `focused` already fetched, not from the window again.
    func frontScreenIndex() -> Int? {
        focused().map { windows.screenIndex(containing: $0.frame) }
    }

    func apply(_ preset: Preset) {
        guard let target = focused() else { return }
        let screen = windows.screenIndex(ofWindow: target.window)
        // A half pressed on a window already in it steps to the next width.
        let current = cyclesHalves ? windows.fraction(ofWindow: target.window)?.frac : nil
        let frac = preset.next(after: current)
        remember(target, frac: frac, screen: screen)
        // Presets are halves and quarters of the screen, not zones, so the
        // zone gap does not apply to them.
        windows.apply(frac: frac, toWindow: target.window, screenIndex: screen)
    }

    /// Throw the front window to the next display along, or the previous one,
    /// wrapping round. It keeps its zone number where the other display's set
    /// has that zone, and its share of the screen otherwise, so a window in
    /// zone 2 of one monitor lands in zone 2 of the next.
    func throwToDisplay(next: Bool) {
        guard let target = focused() else { return }
        let screens = windows.screens()
        guard screens.count > 1 else {
            announce?(String(localized: .hudOneScreenOnly))
            return
        }
        let order = WindowNavigator.displayOrder(screens.map(\.frame))
        let current = windows.screenIndex(ofWindow: target.window)
        guard let position = order.firstIndex(of: current) else { return }
        let destination = order[(position + (next ? 1 : order.count - 1)) % order.count]
        let zones = zonesForScreen?(destination) ?? []
        if let placed = memory.placement(of: target.window),
            placed.screenUUID == ScreenIdentity.uuid(forIndex: current),
            let zone = placed.zoneIndex, zones.indices.contains(zone)
        {
            remember(target, frac: zones[zone].frac, screen: destination, zoneIndex: zone)
            windows.apply(
                frac: zones[zone].frac, toWindow: target.window, screenIndex: destination,
                gap: zoneGap?(destination) ?? 0)
            return
        }
        guard let share = windows.fraction(ofWindow: target.window) else { return }
        remember(target, frac: share.frac, screen: destination)
        windows.apply(frac: share.frac, toWindow: target.window, screenIndex: destination)
    }

    /// Grow or shrink the front window by a step about its centre; the rules
    /// are WindowSizing's. Remembered like a snap, so ⌃⌥0 undoes it too.
    func resize(larger: Bool) {
        guard let target = focused() else { return }
        let screens = windows.screens()
        let screen = windows.screenIndex(ofWindow: target.window)
        guard screens.indices.contains(screen) else { return }
        let visible = screens[screen].visible
        guard visible.width > 0, visible.height > 0 else { return }
        let rect = WindowSizing.resized(
            target.frame, by: larger ? WindowSizing.step : -WindowSizing.step,
            within: visible)
        guard rect != target.frame else { return }
        let frac = FracRect(
            Double((rect.minX - visible.minX) / visible.width),
            Double((rect.minY - visible.minY) / visible.height),
            Double(rect.width / visible.width), Double(rect.height / visible.height))
        remember(target, frac: frac, screen: screen)
        windows.restore(frame: rect, toWindow: target.window)
    }

    /// Snap to the zone the drag overlay draws that number on.
    func snap(toZone number: Int) {
        guard let target = focused() else { return }
        let screen = windows.screenIndex(ofWindow: target.window)
        let zones = zonesForScreen?(screen) ?? []
        guard !zones.isEmpty else {
            announce?(String(localized: .hudEdgeSnappingScreen))
            return
        }
        guard zones.indices.contains(number - 1) else {
            announce?(String(localized: .hudZoneRange(zones.count)))
            return
        }
        let frac = zones[number - 1].frac
        remember(target, frac: frac, screen: screen, zoneIndex: number - 1)
        windows.apply(frac: frac, toWindow: target.window, screenIndex: screen, gap: zoneGap?(screen) ?? 0)
    }

    /// Give a window back the frame it had before Plonk first moved it.
    func unsnap() {
        guard let target = focused() else { return }
        guard let original = memory.takeOriginal(of: target.window) else {
            announce?(String(localized: .hudNeverMoved))
            return
        }
        windows.restore(frame: original, toWindow: target.window)
    }

    /// Raise the next window whose centre shares a zone with this one.
    func cycleZone(backwards: Bool) {
        guard let target = focused() else { return }
        let screenIndex = windows.screenIndex(ofWindow: target.window)
        let zones = zonesForScreen?(screenIndex) ?? []
        let screens = windows.screens()
        guard screens.indices.contains(screenIndex) else { return }
        let visible = screens[screenIndex].visible

        let bounds = screens[screenIndex].frame
        // Sorted, because AX hands windows back front-to-back: cycling raises
        // one, which reorders the list, and an unsorted "next" would bounce
        // between the top two forever without ever reaching a third.
        let all = windows.allWindows()
            .filter { bounds.contains($0.frame.center) }
            .sorted(by: Self.stableOrder)
        guard let current = all.firstIndex(where: { CFEqual($0.window, target.window) }) else { return }
        // Overlapping zones resolve the same way a drop does — smallest wins —
        // and a screen with no zones counts as one, which turns this into
        // "next window over here". Still the useful move.
        let zone =
            zones
            .filter { ZoneGeometry.frame(for: $0.frac, in: visible).contains(target.frame.center) }
            .min { $0.w * $0.h < $1.w * $1.h }
            .map { ZoneGeometry.frame(for: $0.frac, in: visible) } ?? visible

        guard
            let next = WindowNavigator.nextInZone(
                after: current, candidates: all.map(\.frame),
                zone: zone, backwards: backwards)
        else {
            announce?(String(localized: .hudNothingElseInZone))
            return
        }
        windows.focus(all[next].window, of: all[next].app)
    }

    /// Step focus to the nearest window in a direction, across screens.
    func moveFocus(_ direction: WindowNavigator.Direction) {
        guard let target = focused() else { return }
        let all = windows.allWindows().filter { !CFEqual($0.window, target.window) }
        guard
            let index = WindowNavigator.target(
                from: target.frame, candidates: all.map(\.frame),
                direction: direction)
        else { return }
        windows.focus(all[index].window, of: all[index].app)
    }

    /// After a display is plugged in or unplugged, put every window Plonk
    /// placed back at the fraction it was placed at, on the display it was
    /// placed on. Windows whose display is gone are left alone: guessing a new
    /// screen for them would scatter a layout rather than preserve it. Nor are
    /// the ones in `except`, which the desk has already seen to; where it saw
    /// them last is a fresher answer than where Plonk once placed them.
    func restorePlacements(except handled: Set<WindowKey> = []) {
        for placement in memory.placements {
            guard !handled.contains(WindowKey(element: placement.window)),
                let uuid = placement.screenUUID, let index = ScreenIdentity.index(forUUID: uuid),
                mayTouch(placement.window)
            else { continue }
            windows.apply(
                frac: placement.frac, toWindow: placement.window, screenIndex: index,
                gap: zoneGap?(index) ?? 0)
        }
    }

    /// After a screen's zone set is edited or swapped, move every window that
    /// went into a numbered zone to wherever that number is now. A window at a
    /// remembered fraction rather than a zone is left where it is: it was never
    /// in the set that changed.
    func relayout(screenIndex: Int) {
        let zones = zonesForScreen?(screenIndex) ?? []
        guard !zones.isEmpty, let uuid = ScreenIdentity.uuid(forIndex: screenIndex) else { return }
        let gap = zoneGap?(screenIndex) ?? 0
        for placement in memory.placements {
            guard placement.screenUUID == uuid, let zone = placement.zoneIndex,
                zones.indices.contains(zone), mayTouch(placement.window)
            else { continue }
            windows.apply(
                frac: zones[zone].frac, toWindow: placement.window,
                screenIndex: screenIndex, gap: gap)
            memory.record(
                placement.window,
                wasAt: windows.frame(ofWindow: placement.window) ?? .zero,
                placedAt: zones[zone].frac, screenUUID: uuid, zoneIndex: zone)
        }
    }

    /// Apply a whole zone set to the screen under the cursor, by its position
    /// in the list the settings show. PowerToys binds a hotkey per layout in
    /// its editor; here the list is the binding, so a set can be swapped
    /// without opening anything.
    func applyZoneSet(
        number: Int, named names: [String], displayName: (String) -> String,
        assign: (String, Int) -> Void
    ) {
        guard names.indices.contains(number - 1) else {
            announce?(
                String(
                    localized: names.isEmpty
                        ? LocalizedStringResource.hudNoZoneSets
                        : .hudZoneSetCount(names.count)))
            return
        }
        let name = names[number - 1]
        assign(name, ScreenIdentity.indexUnderCursor)
        announce?(displayName(name))
    }

    /// The exclusion list applies to every move Plonk makes on its own, not
    /// just the ones a key started: a display change must not resize a game.
    private func mayTouch(_ window: AXUIElement) -> Bool {
        guard let app = windows.app(ofWindow: window) else { return false }
        return isExcluded?(app) != true
    }

    private func remember(
        _ target: (app: NSRunningApplication, window: AXUIElement, frame: CGRect),
        frac: FracRect, screen: Int, zoneIndex: Int? = nil
    ) {
        memory.record(
            target.window, wasAt: target.frame, placedAt: frac,
            screenUUID: ScreenIdentity.uuid(forIndex: screen), zoneIndex: zoneIndex,
            appKey: target.app.bundleIdentifier)
    }

    /// An order nothing Plonk does can change: the app, then the title, then
    /// where the window sits. Raising a window touches none of those, which is
    /// what keeps a cycle a ring rather than a coin flip.
    private static func stableOrder(
        _ a: (app: NSRunningApplication, window: AXUIElement, frame: CGRect, title: String),
        _ b: (app: NSRunningApplication, window: AXUIElement, frame: CGRect, title: String)
    ) -> Bool {
        if a.app.processIdentifier != b.app.processIdentifier {
            return a.app.processIdentifier < b.app.processIdentifier
        }
        if a.title != b.title { return a.title < b.title }
        if a.frame.minX != b.frame.minX { return a.frame.minX < b.frame.minX }
        return a.frame.minY < b.frame.minY
    }
}

extension CGRect {
    fileprivate var center: CGPoint { CGPoint(x: midX, y: midY) }
}
