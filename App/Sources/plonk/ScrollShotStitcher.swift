import CoreGraphics
import Vision

struct ScrollShotStitcher {
    enum Update: Equatable { case accepted, unchanged, rejected, full }

    static let minimumSide = 32
    private let maximumHeight: Int
    private let maximumPixels: Int
    private var previous: CGImage?
    private var previousSamples: [UInt8] = []
    private(set) var snapshot = ScrollShotImage()

    init(maximumHeight: Int = 24_000, maximumPixels: Int = 40_000_000) {
        self.maximumHeight = maximumHeight
        self.maximumPixels = maximumPixels
    }

    func acceptsSize(width: Int, height: Int) -> Bool {
        width > 0 && height > 0 && height <= maximumHeight && height <= maximumPixels / width
    }

    mutating func append(_ frame: CGImage) -> Update {
        guard let previous else {
            guard acceptsSize(width: frame.width, height: frame.height) else { return .full }
            guard let samples = Self.samples(frame) else { return .rejected }
            accept(frame, samples: samples, strip: frame)
            return .accepted
        }
        guard frame.width == previous.width, frame.height == previous.height,
              let samples = Self.samples(frame) else { return .rejected }
        if Self.matches(previousSamples, samples, offset: 0) { return .unchanged }

        let request = VNTranslationalImageRegistrationRequest(targetedCGImage: frame)
        let handler = VNImageRequestHandler(cgImage: previous)
        guard (try? handler.perform([request])) != nil, let transform = request.results?.first?.alignmentTransform,
              transform.tx.isFinite, abs(transform.tx) < 0.75,
              transform.ty.isFinite, abs(transform.ty) < CGFloat(frame.height) else { return .rejected }

        let displacement = Int(abs(transform.ty).rounded())
        let rowBytes = samples.count / frame.height
        let offset = displacement * rowBytes
        guard displacement > 0, displacement <= frame.height * 3 / 4,
              Self.matches(previousSamples, samples, offset: offset),
              !Self.matches(samples, previousSamples, offset: offset) else { return .rejected }
        guard acceptsSize(width: frame.width, height: snapshot.height + displacement) else { return .full }

        let newRows = CGRect(x: 0, y: frame.height - displacement, width: frame.width, height: displacement)
        // Copy the strip so it does not keep the whole source frame alive.
        guard let strip = frame.cropping(to: newRows),
              let storage = ScrollShotImage.canvas(width: frame.width, height: displacement) else { return .full }
        storage.draw(strip, in: CGRect(x: 0, y: 0, width: frame.width, height: displacement))
        guard let compact = storage.makeImage() else { return .full }
        accept(frame, samples: samples, strip: compact)
        return .accepted
    }

    private mutating func accept(_ frame: CGImage, samples: [UInt8], strip: CGImage) {
        previous = frame
        previousSamples = samples
        snapshot.append(strip)
    }

    // Keep every scanline for exact vertical offsets and sample RGB across the width.
    private static func samples(_ image: CGImage) -> [UInt8]? {
        let width = min(192, image.width)
        var bytes = [UInt8](repeating: 0, count: width * image.height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer in
            guard let context = ScrollShotImage.canvas(width: width, height: image.height,
                                                       data: buffer.baseAddress) else { return false }
            context.interpolationQuality = .none
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: image.height))
            return true
        }
        return drawn ? bytes : nil
    }

    private static func matches(_ old: [UInt8], _ new: [UInt8], offset: Int) -> Bool {
        let count = old.count - offset
        let maximumError = count
        let maximumChanged = count / 400
        var error = 0
        var changed = 0
        for index in stride(from: 0, to: count, by: 4) {
            let oldIndex = index + offset
            let red = abs(Int(old[oldIndex]) - Int(new[index]))
            let green = abs(Int(old[oldIndex + 1]) - Int(new[index + 1]))
            let blue = abs(Int(old[oldIndex + 2]) - Int(new[index + 2]))
            error += red + green + blue
            if max(red, green, blue) > 20 { changed += 1 }
            if error > maximumError || changed > maximumChanged { return false }
        }
        return true
    }
}
