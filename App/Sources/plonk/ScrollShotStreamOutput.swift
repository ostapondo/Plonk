import ScreenCaptureKit

final class ScrollShotStreamOutput: NSObject, SCStreamOutput, SCStreamDelegate {
    let frames: AsyncThrowingStream<CVPixelBuffer, Error>
    private let continuation: AsyncThrowingStream<CVPixelBuffer, Error>.Continuation

    override init() {
        (frames, continuation) = AsyncThrowingStream.makeStream(bufferingPolicy: .bufferingNewest(1))
        super.init()
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen else { return }
        let status = ScreenStreamFrame.status(of: sampleBuffer)
        if status == .stopped {
            continuation.finish()
            return
        }
        guard ScreenStreamFrame.hasImage(status), let pixels = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        continuation.yield(pixels)
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        continuation.finish(throwing: error)
    }
}
