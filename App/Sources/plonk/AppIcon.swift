import AppKit
import SwiftUI

/// Icons come from the bundle on disk, so they show for apps that are not running.
struct AppIcon: View {
    let path: String?
    var size: CGFloat = 20

    var body: some View {
        Group {
            if let path, FileManager.default.fileExists(atPath: path) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: path))
                    .resizable()
            } else {
                Image(systemName: "app.dashed")
                    .resizable()
                    .muted()
            }
        }
        .frame(width: size, height: size)
    }
}
