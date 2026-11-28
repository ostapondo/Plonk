import SwiftUI

struct ShotMosaicSizeControl: View {
    @Binding var blockSize: Int

    var body: some View {
        Stepper(value: $blockSize, in: Annotation.Kind.mosaic.widthRange) {
            HStack(spacing: 6) {
                Text(.mosaicBlockSize)
                Text(.mosaicBlockSizeValue(blockSize)).monospacedDigit()
            }
            .fixedSize()
        }
        .controlSize(.small)
        .accessibilityLabel(Text(.mosaicBlockSize))
        .accessibilityValue(Text(.mosaicBlockSizeValue(blockSize)))
    }
}
