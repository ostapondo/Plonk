import CoreImage
import ScreenCaptureKit

enum ScreenStreamFrame {
    static func status(of sample: CMSampleBuffer) -> SCFrameStatus? {
        guard sample.isValid,
              let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false)
                  as? [[SCStreamFrameInfo: Any]],
              let status = attachments.first?[.status] as? Int else { return nil }
        return SCFrameStatus(rawValue: status)
    }

    static func hasImage(_ status: SCFrameStatus?) -> Bool {
        status == .started || status == .complete
    }

    static func image(from pixels: CVPixelBuffer, using context: CIContext) -> CGImage? {
        let frame = CIImage(cvImageBuffer: pixels)
        return context.createCGImage(frame, from: frame.extent)
    }
}
