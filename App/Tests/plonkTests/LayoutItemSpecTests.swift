import Foundation
import Testing

@testable import plonk

struct LayoutItemSpecTests {

    @Test func parsesFullDictionary() throws {
        let spec = try #require(
            LayoutItemSpec(dict: [
                "app": "Safari",
                "title": "GitHub",
                "screen": 1,
                "frame": ["x": 0, "y": 0.5, "w": 0.5, "h": 0.5],
            ]))
        #expect(spec.app == "Safari")
        #expect(spec.title == "GitHub")
        #expect(spec.screen == 1)
        #expect(abs(spec.h - 0.5) < 0.001)
    }

    @Test func rejectsMissingApp() {
        #expect(LayoutItemSpec(dict: ["frame": ["x": 0, "y": 0, "w": 1, "h": 1]]) == nil)
    }
}
