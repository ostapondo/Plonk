import Foundation
import Testing

@testable import plonk

struct ZoneRectParsingTests {

    @Test func rejectsZeroSize() {
        #expect(ZoneRect(dict: ["x": 0, "y": 0, "w": 0, "h": 1]) == nil)
    }

    @Test func rejectsNegativeOrigin() {
        #expect(ZoneRect(dict: ["x": -0.1, "y": 0, "w": 0.5, "h": 1]) == nil)
    }

    @Test func rejectsZoneReachingPastTheScreen() {
        #expect(ZoneRect(dict: ["x": 0.6, "y": 0, "w": 0.5, "h": 1]) == nil)
        #expect(ZoneRect(dict: ["x": 0, "y": 0.5, "w": 1, "h": 0.7]) == nil)
    }

    @Test func parsesValidDictionary() throws {
        let zone = try #require(ZoneRect(dict: ["x": 0.25, "y": 0, "w": 0.5, "h": 1]))
        #expect(abs(zone.x - 0.25) < 0.001)
        #expect(abs((zone.asDict["w"] as? Double ?? -1) - 0.5) < 0.001)
    }
}
