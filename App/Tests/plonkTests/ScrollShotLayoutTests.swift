import CoreGraphics
import Testing
@testable import plonk

struct ScrollShotLayoutTests {
    private let area = CGRect(x: 0, y: 24, width: 800, height: 580)
    private let pixels = CGSize(width: 320, height: 800)

    @Test func previewGrowsUpFromTheSelectionBottomOnTheRight() {
        let box = CGRect(x: 150, y: 200, width: 320, height: 200)
        let first = ScrollShotLayout.preview(image: box.size, selection: box, area: area)
        let longer = ScrollShotLayout.preview(image: CGSize(width: 320, height: 640), selection: box, area: area)
        #expect(first.minX == box.maxX + 12)
        #expect(first.maxY == box.maxY)
        #expect(first.width == longer.width)
        #expect(longer.maxY == box.maxY)
        #expect(longer.height > first.height)
    }

    @Test func growingPastTheTopShrinksTheWholePreview() {
        let box = CGRect(x: 150, y: 0, width: 320, height: 80)
        let preview = ScrollShotLayout.preview(image: pixels, selection: box, area: area)
        #expect(preview.minY == area.minY)
        #expect(preview.maxY == box.maxY)
        #expect(abs(preview.width / preview.height - pixels.width / pixels.height) < 0.0001)
    }

    @Test func previewUsesTheLeftWhenTheRightIsTooNarrow() {
        let box = CGRect(x: 430, y: 200, width: 320, height: 200)
        let preview = ScrollShotLayout.preview(image: pixels, selection: box, area: area)
        #expect(preview.maxX == box.minX - 12)
        #expect(preview.maxY == box.maxY)
    }

    @Test func fullWidthSelectionUsesAnInsetPreview() {
        let box = CGRect(x: 20, y: 200, width: 750, height: 200)
        let preview = ScrollShotLayout.preview(image: pixels, selection: box, area: area)
        #expect(box.contains(preview))
        #expect(preview.maxX == box.maxX - 12)
        #expect(preview.maxY == box.maxY - 12)
        #expect(abs(preview.width / preview.height - pixels.width / pixels.height) < 0.0001)
    }

    @Test func theSecondaryToolbarAlignsToTheRightEdge() {
        let box = CGRect(x: 150, y: 200, width: 320, height: 200)
        let placement = QuickShotLayout.place(dimensions: CGSize(width: 120, height: 24),
                                              toolbar: CGSize(width: 260, height: 42),
                                              selection: box, area: area, trailingToolbar: true)
        #expect(placement.toolbar.maxX == box.maxX)
        #expect(placement.toolbar.minY == box.maxY + 8)
        #expect(placement.dimensions.minX == box.minX)
    }
}
