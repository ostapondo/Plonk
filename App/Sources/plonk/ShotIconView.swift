import SwiftUI

struct ShotIconView: View {
    let image: NSImage?
    let fallback: String

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image)
                    .renderingMode(.template)
                    .resizable()
            } else {
                Image(systemName: fallback)
                    .font(.system(size: 14))
            }
        }
        .frame(width: 16, height: 16)
    }
}
