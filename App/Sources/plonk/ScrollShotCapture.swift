import CoreImage
import ScreenCaptureKit

enum ScrollShotCapture {
    enum Sampling { case manual, awaitingReference, automatic, stopped }
    typealias OnFrame = @MainActor (ScrollShotStitcher.Update, ScrollShotImage?, CGImage?, UInt64) -> Sampling

    private enum Failure: Error {
        case displayUnavailable
    }

    static func run(displayID: CGDirectDisplayID, source: CGRect, pixels: CGSize,
                    onFrame: @escaping OnFrame)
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
        _ frames: AsyncThrowingStream<ScrollShotStreamOutput.Frame, Error>, pixels: CGSize,
        onFrame: OnFrame
    ) async throws {
        let context = CIContext()
        let clock = ContinuousClock()
        var stitcher = ScrollShotStitcher()
        var sampling = Sampling.manual
        var iterator = frames.makeAsyncIterator()
        while let frame = try await iterator.next() {
            let nextCheck = clock.now.advanced(by: .milliseconds(200))
            try Task.checkCancellation()
            let buffer = frame.pixels
            guard CVPixelBufferGetWidth(buffer) == Int(pixels.width),
                  CVPixelBufferGetHeight(buffer) == Int(pixels.height),
                  let image = ScreenStreamFrame.image(from: buffer, using: context) else { continue }
            var candidate = stitcher
            let update = candidate.append(image, requiresReference: sampling == .awaitingReference)
            if update == .accepted {
                let snapshot = candidate.snapshot
                let preview = snapshot.render(fitting: CGSize(width: 320, height: 1_600))
                try Task.checkCancellation()
                sampling = await onFrame(update, snapshot, preview, frame.displayTime)
                if sampling != .stopped && sampling != .awaitingReference { stitcher = candidate }
            } else {
                try Task.checkCancellation()
                sampling = await onFrame(update, nil, nil, frame.displayTime)
            }
            if sampling == .stopped { return }
            if sampling == .automatic { try await clock.sleep(until: nextCheck) }
        }
    }
}
