import CoreImage
import ScreenCaptureKit

enum ScrollShotCapture {
    private enum Failure: Error {
        case displayUnavailable
    }

    static func run(displayID: CGDirectDisplayID, source: CGRect, pixels: CGSize,
                    onFrame: @MainActor @escaping (ScrollShotStitcher.Update, ScrollShotImage?, CGImage?) -> Void)
        async throws {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        try Task.checkCancellation()
        guard let display = content.displays.first(where: { $0.displayID == displayID }) else {
            throw Failure.displayUnavailable
        }
        let output = ScrollShotStreamOutput()
        let stream = SCStream(filter: content.filterExcludingPlonk(on: display),
                              configuration: configuration(source: source, pixels: pixels), delegate: output)
        try stream.addStreamOutput(output, type: .screen,
                                   sampleHandlerQueue: DispatchQueue(label: "dev.plonk.scroll-shot"))
        try await stream.startCapture()
        do {
            try await process(output.frames, pixels: pixels, onFrame: onFrame)
        } catch {
            try? await stream.stopCapture()
            throw error
        }
        try? await stream.stopCapture()
    }

    static func configuration(source: CGRect, pixels: CGSize) -> SCStreamConfiguration {
        let configuration = SCStreamConfiguration()
        configuration.sourceRect = source
        configuration.width = Int(pixels.width)
        configuration.height = Int(pixels.height)
        configuration.showsCursor = false
        configuration.minimumFrameInterval = CMTime(value: 1, timescale: 15)
        configuration.pixelFormat = kCVPixelFormatType_32BGRA
        return configuration
    }

    private static func process(
        _ frames: AsyncThrowingStream<CVPixelBuffer, Error>, pixels: CGSize,
        onFrame: @MainActor @escaping (ScrollShotStitcher.Update, ScrollShotImage?, CGImage?) -> Void
    ) async throws {
        let context = CIContext()
        var stitcher = ScrollShotStitcher()
        for try await buffer in frames {
            try Task.checkCancellation()
            guard CVPixelBufferGetWidth(buffer) == Int(pixels.width),
                  CVPixelBufferGetHeight(buffer) == Int(pixels.height),
                  let image = ScreenStreamFrame.image(from: buffer, using: context) else { continue }
            let update = stitcher.append(image)
            if update == .accepted {
                let snapshot = stitcher.snapshot
                let preview = snapshot.render(fitting: CGSize(width: 320, height: 1_600))
                await onFrame(update, snapshot, preview)
            } else {
                await onFrame(update, nil, nil)
            }
            if update == .full { return }
        }
    }
}
