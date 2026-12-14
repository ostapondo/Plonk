import AppKit

// Capture goes through /usr/sbin/screencapture: it gives the native crosshair
// and window picker for free, and handles the Screen Recording permission the
// same way the system shortcuts do.

enum CaptureMode: String {
    case region
    case window
    case screen

    var quickShotNeedsHiddenWindows: Bool { self == .window }

    /// Read out loud rather than sent over the API, which uses `rawValue`.
    var title: LocalizedStringResource {
        switch self {
        case .region: return .captureRegion
        case .window: return .captureWindow
        case .screen: return .captureScreen
        }
    }

    var arguments: [String] {
        switch self {
        case .region: return ["-i", "-o"]
        case .window: return ["-i", "-w"]
        case .screen: return []
        }
    }
}

enum ScreenshotManager {

    enum Destination {
        case folder(String)
        case path(String)

        var url: URL {
            switch self {
            case .folder(let folder):
                let dir = URL(fileURLWithPath: (folder as NSString).expandingTildeInPath, isDirectory: true)
                return dir.appendingPathComponent(fileName(for: Date()))
            case .path(let path):
                var expanded = (path as NSString).expandingTildeInPath
                if !expanded.lowercased().hasSuffix(".png") { expanded += ".png" }
                return URL(fileURLWithPath: expanded)
            }
        }
    }

    /// The interactive modes wait for the user, so this never blocks the caller.
    /// `completion` runs on the main queue with nil when the user cancels.
    static func capture(_ mode: CaptureMode, completion: @escaping (NSImage?) -> Void) {
        if mode == .window {
            launch(mode.arguments, whiteBackground: true) { completion($0.image) }
        } else {
            run(mode.arguments, completion: completion)
        }
    }

    /// Captures a rect given in CG coordinates — origin top-left of the primary
    /// display — without asking the user for anything. `screencapture -R` takes
    /// exactly that space, which is why regions are carried in it everywhere.
    @discardableResult
    static func captureRegion(_ region: CGRect, completion: @escaping (NSImage?) -> Void) -> Process? {
        let rect = "\(Int(region.minX)),\(Int(region.minY)),\(Int(region.width)),\(Int(region.height))"
        return run(["-R", rect], completion: completion)
    }

    /// Photographs one window by id, whatever is stacked on top of it, and
    /// without raising it or taking focus. `-l` asks the window server for that
    /// window's own image. Agent captures omit shadows by default.
    @discardableResult
    static func captureWindow(_ id: CGWindowID, includingShadow: Bool = false,
                              completion: @escaping (NSImage?) -> Void) -> Process? {
        run((includingShadow ? [] : ["-o"]) + ["-l", String(id)], completion: completion)
    }

    enum CaptureOutcome {
        case captured(NSImage)
        case noImage
        case failed

        var image: NSImage? {
            if case .captured(let image) = self { return image }
            return nil
        }
    }

    @discardableResult
    static func pickWindow(completion: @escaping (CaptureOutcome) -> Void) -> Process? {
        launch(CaptureMode.window.arguments, completion: completion)
    }

    @discardableResult
    private static func run(_ arguments: [String], completion: @escaping (NSImage?) -> Void) -> Process? {
        launch(arguments) { completion($0.image) }
    }

    @discardableResult
    private static func launch(_ arguments: [String], whiteBackground: Bool = false,
                               completion: @escaping (CaptureOutcome) -> Void) -> Process? {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("plonk-capture-\(UUID().uuidString).png")
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        task.arguments = ["-x"] + arguments + [url.path]
        task.terminationHandler = { finished in
            // No file is not a failure by itself: interactive modes exit with no image when
            // the user backs out, and callers tell that from a refusal by the permission.
            let result: CaptureOutcome
            if let image = NSImage(contentsOf: url) {
                if whiteBackground {
                    result = ShotBitmap(capture: image)?.compositedOnWhite().map(CaptureOutcome.captured) ?? .failed
                } else {
                    result = .captured(image)
                }
            } else {
                if finished.terminationStatus != 0 {
                    NSLog("Plonk: screencapture exited \(finished.terminationStatus) with no image")
                }
                result = .noImage
            }
            try? FileManager.default.removeItem(at: url)
            DispatchQueue.main.async { completion(result) }
        }
        do {
            try task.run()
            return task
        } catch {
            NSLog("Plonk: screencapture failed to launch: \(error)")
            DispatchQueue.main.async { completion(.failed) }
            return nil
        }
    }

    /// Timestamped file name, e.g. "Plonk 2026-08-07 at 14.05.12.png".
    static func fileName(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        return "Plonk \(formatter.string(from: date)).png"
    }

    static func pngData(from image: NSImage) -> Data? {
        if let rep = image.representations.compactMap({ $0 as? NSBitmapImageRep }).first,
           let data = rep.representation(using: .png, properties: [:]) {
            return data
        }
        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff) else { return nil }
        return rep.representation(using: .png, properties: [:])
    }

    @discardableResult
    static func copyToClipboard(_ image: NSImage) -> Bool {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        if let data = pngData(from: image) {
            return pasteboard.setData(data, forType: .png)
        }
        return pasteboard.writeObjects([image])
    }

    /// Writes the image, creating missing directories. Returns the path.
    static func save(_ image: NSImage, to destination: Destination) -> String? {
        let url = destination.url
        guard let data = pngData(from: image) else { return nil }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                 withIntermediateDirectories: true)
        do {
            try data.write(to: url, options: .atomic)
            return url.path
        } catch {
            NSLog("Plonk: failed to write screenshot: \(error)")
            return nil
        }
    }

    /// Pixels per point, so exports keep the capture's native resolution.
    static func nativeScale(of image: NSImage) -> CGFloat {
        let widest = image.representations.map(\.pixelsWide).max() ?? 0
        guard widest > 0, image.size.width > 0 else { return 1 }
        return CGFloat(widest) / image.size.width
    }

    /// A copy no larger than `maxDimension` on its longest side, or nil when
    /// the image already fits. Used to keep agent payloads small.
    static func downscaled(_ image: NSImage, maxDimension: CGFloat) -> NSImage? {
        let scale = nativeScale(of: image)
        let pixelWidth = image.size.width * scale
        let pixelHeight = image.size.height * scale
        let longest = max(pixelWidth, pixelHeight)
        guard longest > maxDimension, longest > 0 else { return nil }

        let ratio = maxDimension / longest
        let size = NSSize(width: max((pixelWidth * ratio).rounded(), 1),
                          height: max((pixelHeight * ratio).rounded(), 1))
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ) else { return nil }
        rep.size = size

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(in: NSRect(origin: .zero, size: size))
        NSGraphicsContext.restoreGraphicsState()

        let result = NSImage(size: size)
        result.addRepresentation(rep)
        return result
    }

    /// The previous preview, dropped when the next one is written. Only the
    /// agent reads these, and it has moved on by then.
    private static var lastPreview: URL?

    /// Writes a copy sized for an agent to look at, into the temporary
    /// directory. Returns nil when the original is already small enough.
    static func writePreview(_ image: NSImage, maxDimension: CGFloat) -> String? {
        guard let small = downscaled(image, maxDimension: maxDimension) else { return nil }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("plonk-preview-\(UUID().uuidString).png")
        guard let path = save(small, to: .path(url.path)) else { return nil }
        if let previous = lastPreview { try? FileManager.default.removeItem(at: previous) }
        lastPreview = URL(fileURLWithPath: path)
        return path
    }
}
