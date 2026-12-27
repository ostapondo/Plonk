import AppKit
import Testing

@testable import plonk

@Suite struct ZonePaintTests {
    @Test func theTargetIsOutlinedAndStronger() {
        let tint = Ink.zoneTint(0)
        let idle = ZonePaint(tint: tint, opacity: 1, target: false)
        let target = ZonePaint(tint: tint, opacity: 1, target: true)
        #expect(idle.outline == nil)
        #expect(target.outline == .white)
        #expect(idle.fill.alphaComponent < target.fill.alphaComponent)
    }

    @Test func theUsersOpacityScalesTheColourAndNotTheText() {
        let faint = ZonePaint(tint: .red, opacity: 0.5, target: false)
        #expect(abs(faint.fill.alphaComponent - 0.4) < 0.001)
        #expect(faint.ink.alphaComponent == ZonePaint(tint: .red, opacity: 1, target: false).ink.alphaComponent)
    }

    @Test func aLightColourGetsDarkNumbers() {
        for index in 0..<6 { #expect(ZonePaint.ink(on: Ink.zoneTint(index)) == .white) }
        #expect(ZonePaint.ink(on: NSColor(srgbRed: 1, green: 0.9, blue: 0.2, alpha: 1)) != .white)
    }

    @Test func labelsFitTheZone() {
        let big = ZoneLabels(zone: CGSize(width: 851, height: 856), named: false, numbered: true)
        #expect(big.numberSize == 88)
        #expect(big.showsFraction)
        let column = ZoneLabels(zone: CGSize(width: 120, height: 856), named: true, numbered: true)
        #expect(column.numberSize < 45)
        #expect(!column.showsFraction)
        #expect(column.numberBaseline > column.nameBaseline)
        #expect(ZoneLabels.fraction(ZoneRect(0, 0, 1.0 / 3, 0.5)) == "0.33 × 0.5")
    }
}
