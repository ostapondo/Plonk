import CoreImage
import ScreenCaptureKit

enum ScreenStreamImage {
    static func hasImage(_ status: SCFrameStatus?) -> Bool { status == .started || status == .complete }

    static func status(of sample: CMSampleBuffer) -> SCFrameStatus? {
        guard sample.isValid,
            let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false)
                as? [[SCStreamFrameInfo: Any]],
            let status = attachments.first?[.status] as? Int
        else { return nil }
        return SCFrameStatus(rawValue: status)
    }

    static func make(from sample: CMSampleBuffer, using context: CIContext) -> CGImage? {
        guard hasImage(status(of: sample)), let pixels = CMSampleBufferGetImageBuffer(sample) else { return nil }
        return make(from: pixels, using: context)
    }

    static func make(from pixels: CVPixelBuffer, using context: CIContext) -> CGImage? {
        let frame = CIImage(cvImageBuffer: pixels)
        return context.createCGImage(frame, from: frame.extent)
    }
}
