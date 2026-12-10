import CoreImage
import ScreenCaptureKit

enum ScreenStreamImage {
    static func hasImage(_ status: SCFrameStatus?) -> Bool { status == .started || status == .complete }

    static func make(from sample: CMSampleBuffer, using context: CIContext) -> CGImage? {
        guard sample.isValid,
              let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false)
                  as? [[SCStreamFrameInfo: Any]],
              let status = attachments.first?[.status] as? Int,
              hasImage(SCFrameStatus(rawValue: status)),
              let pixels = CMSampleBufferGetImageBuffer(sample) else { return nil }
        let frame = CIImage(cvImageBuffer: pixels)
        return context.createCGImage(frame, from: frame.extent)
    }
}
