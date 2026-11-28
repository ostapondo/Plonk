import SwiftUI

struct ShotMosaicSettingRow: View {
    @Binding var blockSize: Int
    @State private var invalid = false

    var body: some View {
        SettingBlock {
            VStack(alignment: .trailing, spacing: 3) {
                HStack(spacing: 8) {
                    Label { Text(.toolMosaic) } icon: { Image(systemName: Annotation.Kind.mosaic.symbol) }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(.mosaicBlockSize)
                    AnnotationWidthField(kind: .mosaic, width: $blockSize, invalid: $invalid)
                        .frame(width: 48, height: 22)
                    Text(.mosaicPixelUnit)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if invalid {
                    Text(.mosaicBlockSizeRange)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
    }
}
