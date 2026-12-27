import Testing

@testable import plonk

struct PageWordingTests {
    @Test func theAwakeTileTellsWantedFromRunning() {
        #expect(HomePage.awakeTitle(held: false, on: false) == .homeKeepAwake)
        #expect(HomePage.awakeTitle(held: true, on: true) == .homeAwakeOn)
        #expect(HomePage.awakeTitle(held: true, on: false) == .menuOnHold)
    }

    @Test func aScreenIsNamedWithItsResolutionWhereThereIsOne() {
        let model = AppModel()
        model.screenNames = ["Studio Display", ""]
        model.screenDescriptions = ["5120 × 2880", ""]
        #expect(model.screenTitle(0) == "Studio Display · 5120 × 2880")
        #expect(model.screenTitle(1) == "Display 2")
    }
}
