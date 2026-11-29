import SwiftUI

struct ShotMosaicSizeSlider: View {
    @Binding var blockSize: Int

    var body: some View {
        let range = Annotation.Kind.mosaic.widthRange
        let position = Binding(
            get: { Double(blockSize) },
            set: { blockSize = Int($0.rounded()) }
        )
        HStack(spacing: 6) {
            Slider(value: position, in: Double(range.lowerBound)...Double(range.upperBound), step: 1) {
                Text(.mosaicBlockSize)
            }
            .frame(width: 180)
            .accessibilityValue(Text(.mosaicBlockSizeValue(blockSize)))
            Text(.mosaicBlockSizeValue(blockSize))
                .monospacedDigit()
                .fixedSize()
                .accessibilityHidden(true)
        }
        .controlSize(.small)
    }
}
