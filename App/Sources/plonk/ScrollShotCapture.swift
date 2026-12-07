import CoreImage
import ScreenCaptureKit

enum ScrollShotCapture {
    struct Check {
        let revision: UInt64
        let requiresReference: Bool
        let automatic: ScrollShotAutoCycle.Observation?
    }

    enum Disposition { case keep, discard, stop }
    typealias CheckFrame = @MainActor (UInt64) -> Check?
    typealias OnFrame = @MainActor (ScrollShotStitcher.Update, ScrollShotImage?, CGImage?, UInt64, Check) -> Disposition

    private enum Failure: Error {
        case displayUnavailable
        case frameUnavailable
    }

    static func run(displayID: CGDirectDisplayID, source: CGRect, pixels: CGSize,
                    checkFrame: @escaping CheckFrame, onFrame: @escaping OnFrame)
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
            try await process(output.frames, pixels: pixels, checkFrame: checkFrame, onFrame: onFrame)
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
        checkFrame: CheckFrame, onFrame: OnFrame
    ) async throws {
        let context = CIContext()
        var stitcher = ScrollShotStitcher()
        for try await frame in frames {
            try Task.checkCancellation()
            let buffer = frame.pixels
            guard CVPixelBufferGetWidth(buffer) == Int(pixels.width),
                  CVPixelBufferGetHeight(buffer) == Int(pixels.height),
                  let check = await checkFrame(frame.displayTime) else { continue }
            guard let image = ScreenStreamFrame.image(from: buffer, using: context) else {
                throw Failure.frameUnavailable
            }
            var candidate = stitcher
            let update = candidate.append(image, requiresReference: check.requiresReference)
            let snapshot = update == .accepted ? candidate.snapshot : nil
            let preview = snapshot?.render(fitting: CGSize(width: 320, height: 1_600))
            try Task.checkCancellation()
            switch await onFrame(update, snapshot, preview, frame.displayTime, check) {
            case .keep: stitcher = candidate
            case .discard: break
            case .stop: return
            }
        }
    }
}
