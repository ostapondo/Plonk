import ScreenCaptureKit

final class ScrollShotStreamOutput: NSObject, SCStreamOutput, SCStreamDelegate {
    struct Frame {
        let pixels: CVPixelBuffer
        let displayTime: UInt64
    }

    let frames: AsyncThrowingStream<Frame, Error>
    private let continuation: AsyncThrowingStream<Frame, Error>.Continuation
    private var latestPixels: CVPixelBuffer?
    private var lastDisplayTime: UInt64 = 0

    override init() {
        (frames, continuation) = AsyncThrowingStream.makeStream(bufferingPolicy: .bufferingNewest(1))
        super.init()
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen else { return }
        let status = ScreenStreamImage.status(of: sampleBuffer)
        if status == .stopped {
            continuation.finish()
            return
        }
        guard
            let attachments = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: false)
                as? [[SCStreamFrameInfo: Any]],
            let displayTime = (attachments.first?[.displayTime] as? NSNumber)?.uint64Value,
            displayTime > lastDisplayTime
        else { return }
        lastDisplayTime = displayTime
        if ScreenStreamImage.hasImage(status), let pixels = CMSampleBufferGetImageBuffer(sampleBuffer) {
            latestPixels = pixels
        } else if status != .idle {
            latestPixels = nil
        }
        guard let pixels = latestPixels else { return }
        continuation.yield(Frame(pixels: pixels, displayTime: displayTime))
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        continuation.finish(throwing: error)
    }
}
