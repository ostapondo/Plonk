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
        // A white line on a white desktop needs a dark one round it.
        #expect(idle.edge == nil)
        #expect(target.edge == NSColor.black.withAlphaComponent(0.6))
        #expect(idle.fill.alphaComponent < target.fill.alphaComponent)
    }

    @Test func theUsersOpacityScalesTheColourAndNotTheText() {
        let faint = ZonePaint(tint: .red, opacity: 0.5, target: false)
        let full = ZonePaint(tint: .red, opacity: 1, target: false)
        #expect(abs(faint.fill.alphaComponent - full.fill.alphaComponent / 2) < 0.001)
        #expect(faint.ink == full.ink)
    }

    /// The labels go down to 13 points, so they need 4.5 and not the 3 that is
    /// enough for the numerals. A white desktop is the worst there is.
    @Test func labelsReadOverAnyDesktopAtTheDefaultOpacity() throws {
        let opacity = CGFloat(Config().zoneOpacity)
        for index in 0..<6 {
            for target in [true, false] {
                let paint = ZonePaint(tint: Ink.zoneTint(index), opacity: opacity, target: target)
                #expect(paint.ink.alphaComponent == 1)
                for desktop in [NSColor.white, .black] {
                    #expect(ZonePaint.contrast(paint.ink, try over(desktop, paint.fill)) >= 4.5)
                }
            }
        }
    }

    @Test func aLightColourKeepsItsLabelsReadable() throws {
        let yellow = NSColor(srgbRed: 1, green: 0.9, blue: 0.2, alpha: 1)
        for target in [true, false] {
            let paint = ZonePaint(tint: yellow, opacity: 1, target: target)
            #expect(ZonePaint.contrast(paint.ink, try over(.black, paint.fill)) >= 4.5)
        }
    }

    private func over(_ desktop: NSColor, _ fill: NSColor) throws -> NSColor {
        let opaque = fill.withAlphaComponent(1)
        return try #require(
            desktop.usingColorSpace(.sRGB)?.blended(withFraction: fill.alphaComponent, of: opaque))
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
    }
}
