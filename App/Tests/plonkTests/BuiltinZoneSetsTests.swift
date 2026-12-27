import Foundation
import Testing

@testable import plonk

struct BuiltinZoneSetsTests {

    @Test func allSetsStayInBoundsAndDoNotOverlap() {
        for (name, zones) in BuiltinZoneSets.all {
            #expect(!zones.isEmpty, Comment(rawValue: name))
            for z in zones {
                #expect(z.x >= 0 && z.y >= 0, Comment(rawValue: name))
                #expect(z.x + z.w <= 1.0001 && z.y + z.h <= 1.0001, Comment(rawValue: name))
            }
            #expect(!ZoneGeometry.overlaps(zones, at: Array(zones.indices)), Comment(rawValue: name))
        }
    }

    @Test func defaultSetExists() {
        #expect(BuiltinZoneSets.all[BuiltinZoneSets.defaultName] != nil)
    }

    @Test func builtinSetsTileTheWholeScreen() {
        for (name, zones) in BuiltinZoneSets.all {
            let area = zones.reduce(0.0) { $0 + $1.w * $1.h }
            #expect(abs(area - 1.0) < 0.001, "\(name)")
            #expect(!ZoneGeometry.overlaps(zones, at: Array(zones.indices)), "\(name)")
        }
    }
}
