import Foundation
import Testing

@testable import plonk

struct PageLayoutTests {
    private let button = CGSize(width: 100, height: 32)

    @Test func buttonsWrapWhenTheWidthRunsOut() {
        let layout = FlowLayout(spacing: 8)
        let sizes = Array(repeating: button, count: 3)
        #expect(layout.lines(of: sizes, within: 316).map(\.items) == [[0, 1, 2]])
        #expect(layout.lines(of: sizes, within: 315).map(\.items) == [[0, 1], [2]])
        #expect(layout.lines(of: sizes, within: 60).map(\.items) == [[0], [1], [2]])
        #expect(layout.lines(of: sizes, within: 316).first?.width == 316)
        #expect(layout.lines(of: [], within: 100).isEmpty)
    }

    /// The page of the narrowest window with a full sidebar, 780, still has room for two columns; the narrowest
    /// window, with the icon rail, does not.
    @Test func columnsStackOnlyWhereTheyWouldBeCramped() {
        let layout = ColumnsLayout(breakpoint: 500)
        #expect(layout.columnWidth(in: 506) == 233)
        #expect(layout.columnWidth(in: 526) == 243)
        #expect(layout.columnWidth(in: 494) == nil)
    }
}
