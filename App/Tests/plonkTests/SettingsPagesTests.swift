import Testing

@testable import plonk

struct SettingsPagesTests {
    @Test func updateStatusIsShownInEveryPhaseThatHasSomethingToSay() {
        for phase in ["idle", "checking", "downloading", "verifying", "installing"] {
            #expect(UpdatePage.notice(phase: phase, status: "Text") == Notice(text: "Text", tone: .plain))
        }
        #expect(UpdatePage.notice(phase: "failed", status: "Text")?.tone == .error)
        #expect(UpdatePage.notice(phase: "idle", status: "") == nil)
        // The version on offer has a row of its own.
        #expect(UpdatePage.notice(phase: "available", status: "Text") == nil)
    }

    @Test func aWeekStartsWhereTheLocaleSaysItDoes() {
        #expect(WeekdayPicker.week(startingOn: 1) == [1, 2, 3, 4, 5, 6, 7])
        #expect(WeekdayPicker.week(startingOn: 2) == [2, 3, 4, 5, 6, 7, 1])
        #expect(WeekdayPicker.week(startingOn: 7) == [7, 1, 2, 3, 4, 5, 6])
    }
}
