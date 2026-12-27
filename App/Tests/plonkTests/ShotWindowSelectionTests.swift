import CoreGraphics
import Testing

@testable import plonk

struct ShotWindowSelectionTests {
    let first = CGRect(x: 0, y: 0, width: 600, height: 400)
    let second = CGRect(x: 600, y: 0, width: 800, height: 600)

    @Test func shiftClicksCanAddMultipleWindows() {
        var selection = ShotWindowSelection()
        selection.toggle(7, on: first)
        selection.toggle(12, on: first)
        #expect(selection.ids == [7, 12])
    }

    @Test func clickingAChosenWindowAgainRemovesIt() {
        var selection = ShotWindowSelection()
        selection.toggle(7, on: first)
        selection.toggle(12, on: first)
        selection.toggle(7, on: first)
        #expect(selection.ids == [12])
    }

    @Test func confirmingConsumesTheChosenWindows() {
        var selection = ShotWindowSelection()
        selection.toggle(7, on: first)
        let confirmed = selection.take()
        #expect(confirmed == [7])
        #expect(selection.ids.isEmpty)
    }

    @Test func firstClickLocksTheGroupUntilTheLastWindowIsRemoved() {
        var selection = ShotWindowSelection()
        selection.toggle(7, on: first)
        #expect(!selection.accepts(second))
        selection.toggle(7, on: second)
        selection.toggle(12, on: second)
        #expect(selection.ids == [7])
        selection.toggle(7, on: first)
        #expect(selection.accepts(second))
        selection.toggle(12, on: second)
        #expect(selection.ids == [12])
        #expect(selection.display == second)
        _ = selection.take()
        #expect(selection.accepts(first))
    }
}
