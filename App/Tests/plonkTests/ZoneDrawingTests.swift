import CoreGraphics
import Testing

@testable import plonk

struct ZoneDrawingTests {
    private let priority = BuiltinZoneSets.all["Priority"] ?? []

    // MARK: - Ruler

    @Test func theRulerNamesEveryEdgeOnce() {
        #expect(ZoneDrawing.rulerValues(for: priority, width: 5120) == [0, 3072, 5120])
        let thirds = BuiltinZoneSets.all["Thirds"] ?? []
        #expect(ZoneDrawing.rulerValues(for: thirds, width: 3440) == [0, 1147, 2293, 3440])
        let quarters = BuiltinZoneSets.all["Quarters"] ?? []
        #expect(ZoneDrawing.rulerValues(for: quarters, width: 1080) == [0, 540, 1080])
    }

    @Test func theRulerKeepsTheScreensOwnEdges() {
        #expect(ZoneDrawing.rulerValues(for: [], width: 1512) == [0, 1512])
        #expect(ZoneDrawing.rulerValues(for: [ZoneRect(0.25, 0, 0.5, 1)], width: 1000) == [0, 250, 750, 1000])
    }

    @Test func rulerLabelsStayInsideTheTrack() {
        let labels = ZoneDrawing.ruler(for: priority, width: 5120, track: 750, digit: 7)
        #expect(labels.map(\.value) == [0, 3072, 5120])
        #expect(labels.first?.x == 0)
        #expect(labels[1].x == 0.6 * 750 - 14)
        #expect(labels[2].x == 722)
    }

    @Test func rulerLabelsThatWouldCollideAreLeftOut() {
        let close = [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.01, 1), ZoneRect(0.51, 0, 0.48, 1)]
        let labels = ZoneDrawing.ruler(for: close, width: 1000, track: 300, digit: 7)
        #expect(labels.map(\.value) == [0, 500, 1000])
        #expect(ZoneDrawing.ruler(for: close, width: 0, track: 300, digit: 7).isEmpty)
    }

    // MARK: - Screens

    @Test func aPortraitScreenKeepsItsShape() {
        let landscape = ZoneDrawing.canvas(for: CGSize(width: 5120, height: 2880), width: 764, height: 248)
        #expect(landscape == CGSize(width: 764, height: 248))
        let portrait = ZoneDrawing.canvas(for: CGSize(width: 1080, height: 1920), width: 764, height: 248)
        #expect(portrait == CGSize(width: 225, height: 400))
        #expect(ZoneDrawing.fit(CGSize(width: 1080, height: 1920), in: CGSize(width: 42, height: 32)).width == 18)
    }

    @Test func cardsWrapBeforeTheirNamesRunOut() {
        func columns(_ count: Int, _ width: CGFloat) -> Int {
            ZoneDrawing.columns(for: count, in: width, minimum: 180, spacing: 8)
        }
        #expect(columns(4, 764) == 4)
        #expect(columns(4, 526) == 2)
        #expect(columns(2, 764) == 2)
        #expect(columns(3, 100) == 1)
    }

    // MARK: - A zone

    @Test func aZoneIsDrawnInFromItsEdgeAndNeverVanishes() {
        let size = CGSize(width: 100, height: 50)
        #expect(
            ZoneDrawing.frame(ZoneRect(0.5, 0, 0.5, 1), in: size, edge: 2)
                == CGRect(x: 52, y: 2, width: 46, height: 46))
        #expect(ZoneDrawing.frame(ZoneRect(0, 0, 0.01, 1), in: size, edge: 2).width == 1)
    }

    @Test func aSmallPictureHasSmallerNumerals() {
        #expect(ZoneDrawing.tile(CGSize(width: 446, height: 232), keys: 0, numeral: 22).numeral == 22)
        #expect(ZoneDrawing.tile(CGSize(width: 8, height: 8), keys: 0, numeral: 22).numeral == 11)
    }

    @Test func theNumeralShrinksWithTheZoneAndTheKeysGiveWayToIt() {
        let large = ZoneDrawing.tile(CGSize(width: 446, height: 232), keys: 60)
        #expect(large.numeral == 56)
        #expect(large.showsKeys)
        let narrow = ZoneDrawing.tile(CGSize(width: 60, height: 200), keys: 60)
        #expect(narrow.numeral == 56)
        #expect(!narrow.showsKeys)
        let square = ZoneDrawing.tile(CGSize(width: 91, height: 80), keys: 60)
        #expect(square.numeral == 30)
        #expect(square.showsKeys)
        let short = ZoneDrawing.tile(CGSize(width: 300, height: 40), keys: 60)
        #expect(short.numeral == 28)
        #expect(short.showsKeys)
        #expect(!ZoneDrawing.tile(CGSize(width: 446, height: 232), keys: 0).showsKeys)
    }

    @Test func theFractionReadsAsAnAgentSendsIt() {
        #expect(ZoneDrawing.fraction(ZoneRect(0, 0, 0.6, 1)) == "0.6 × 1")
        #expect(ZoneDrawing.fraction(ZoneRect(0, 0, 1.0 / 3, 0.5)) == "0.33 × 0.5")
        #expect(ZoneDrawing.fraction(ZoneRect(0, 0, 0.05, 0.999)) == "0.05 × 1")
    }

    // MARK: - The line of sets

    private func visible(_ active: Int?, _ available: CGFloat) -> [Int] {
        ZoneDrawing.visible(
            Array(repeating: 100, count: 6), active: active, available: available, menu: 80, spacing: 0)
    }

    @Test func everySetIsDrawnWhereTheyFit() {
        #expect(visible(2, 600) == [0, 1, 2, 3, 4, 5])
    }

    @Test func theActiveSetNeverGoesIntoTheMenu() {
        #expect(visible(0, 400) == [0, 1, 2])
        #expect(visible(5, 400) == [0, 1, 5])
        #expect(visible(5, 50) == [5])
        #expect(visible(nil, 400) == [0, 1, 2])
    }
}
