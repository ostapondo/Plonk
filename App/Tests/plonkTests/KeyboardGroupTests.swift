import Testing

@testable import plonk

struct KeyboardGroupsTests {
    /// The page is the list of every shortcut, so a new action that nobody
    /// files has to fail here rather than go missing.
    @Test func everyShortcutIsOnThePageOnce() {
        let filed = KeyboardGroup.columns { _ in true }.joined().flatMap(\.rows).flatMap(\.actions)
        let all = (KeyboardGroup.general + filed).map(\.rawValue).sorted()
        #expect(all == HotkeyAction.allCases.map(\.rawValue).sorted())
    }

    @Test func everyZoneShortcutIsOnTheZonesTabOnce() {
        let owned = HotkeyAction.owned(by: "zones").map(\.rawValue).sorted()
        #expect(ZonesShortcuts.shown.map(\.rawValue).sorted() == owned)
    }

    @Test func aFeatureThatIsOffHasNoRows() {
        let columns = KeyboardGroup.columns { $0 != .voice }
        let actions = columns.joined().flatMap(\.rows).flatMap(\.actions)
        #expect(!actions.contains(.voice))
        #expect(actions.contains(.ruler))
    }

    /// Zones owns the whole left column.
    @Test func anEmptyColumnIsNotDrawn() {
        #expect(KeyboardGroup.columns { _ in true }.count == 2)
        #expect(KeyboardGroup.columns { $0 != .zones }.count == 1)
        #expect(KeyboardGroup.columns { _ in false }.isEmpty)
    }

    // MARK: - Runs

    private func parts(_ config: Config = Config()) -> [String: [String]] {
        Dictionary(uniqueKeysWithValues: config.resolvedHotkeys.map { ($0.key.rawValue, $0.value.parts) })
    }

    @Test func theDefaultsReadAsOneSpan() {
        #expect(ShortcutRun.zones.actions.count == 9)
        #expect(ShortcutRun.zones.summary(parts()) == .keys(["⌃", "⌥", "1–9"]))
        #expect(ShortcutRun.zoneSets.summary(parts()) == .keys(["⌃", "⌥", "⇧", "1–9"]))
        #expect(ShortcutRun.focus.summary(parts()) == .keys(["⌃", "⌥", "⇧", "←↑↓→"]))
    }

    @Test func oneChangedShortcutStopsTheSpan() {
        var changed = parts()
        changed["zone4"] = ["⌃", "⌥", "⌘", "4"]
        #expect(ShortcutRun.zones.summary(changed) == .custom)
        var cleared = parts()
        cleared["zone4"] = []
        #expect(ShortcutRun.zones.summary(cleared) == .custom)
        cleared["zone4"] = parts()["zone4"]
        cleared["zone1"] = nil
        #expect(ShortcutRun.zones.summary(cleared) == .custom)
        #expect(ShortcutRun.zones.summary([:]) == .unbound)
    }
}
