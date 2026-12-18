import AppKit
import CoreImage
import ScreenCaptureKit

final class PinnedShotStream: NSObject, SCStreamOutput, SCStreamDelegate {
    private enum Failure: Error {
        case displayUnavailable
        case firstFrameTimedOut
    }

    private var stream: SCStream?
    private let frames: AsyncThrowingStream<CGImage, Error>
    private let continuation: AsyncThrowingStream<CGImage, Error>.Continuation
    private let context = CIContext()

    override init() {
        (frames, continuation) = AsyncThrowingStream.makeStream(bufferingPolicy: .bufferingNewest(1))
        super.init()
    }

    @MainActor
    static func start(source: PinnedShotSource) async throws -> (PinnedShotStream, CGImage) {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        try Task.checkCancellation()
        guard let screen = source.screen,
              let display = content.displays.first(where: { $0.displayID == source.displayID }),
              CGRect(origin: .zero, size: display.frame.size).contains(source.rect)
        else { throw Failure.displayUnavailable }

        let output = PinnedShotStream()
        let configuration = ShotDisplayCapture.configuration(displaySize: source.rect.size,
                                                               scale: screen.backingScaleFactor)
        configuration.width = max(configuration.width, 1)
        configuration.height = max(configuration.height, 1)
        configuration.sourceRect = source.rect
        configuration.minimumFrameInterval = CMTime(value: 1, timescale: 30)
        let stream = SCStream(filter: content.filterExcludingPlonk(on: display),
                              configuration: configuration, delegate: output)
        try stream.addStreamOutput(output, type: .screen, sampleHandlerQueue: DispatchQueue(label: "dev.plonk.pin"))
        try await stream.startCapture()
        output.stream = stream

        let timeout = Task {
            try await Task.sleep(for: .seconds(3))
            output.continuation.finish(throwing: Failure.firstFrameTimedOut)
        }
        defer { timeout.cancel() }
        do {
            var iterator = output.frames.makeAsyncIterator()
            guard let image = try await iterator.next() else { throw CancellationError() }
            try Task.checkCancellation()
            return (output, image)
        } catch {
            output.stop()
            throw error
        }
    }

    @MainActor
    func deliverFrames(_ onFrame: @MainActor (CGImage) -> Void) async {
        do {
            for try await frame in frames {
                try Task.checkCancellation()
                onFrame(frame)
            }
        } catch {
            // The last valid image remains available to freeze.
        }
    }

    @MainActor
    func stop() {
        continuation.finish()
        guard let stream else { return }
        self.stream = nil
        Task { try? await stream.stopCapture() }
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, let frame = ScreenStreamImage.make(from: sample, using: context) else { return }
        continuation.yield(frame)
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        continuation.finish(throwing: error)
    }
}
