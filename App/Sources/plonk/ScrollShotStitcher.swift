import CoreGraphics

struct ScrollShotStitcher {
    enum Update: Equatable { case accepted, unchanged, rejected, full }

    static let minimumSide = 32
    private let maximumHeight: Int
    private let maximumPixels: Int
    private var previousSamples: [UInt8] = []
    private var footer: Int?
    private(set) var snapshot = ScrollShotImage()

    init(maximumHeight: Int = 24_000, maximumPixels: Int = 40_000_000) {
        self.maximumHeight = maximumHeight
        self.maximumPixels = maximumPixels
    }

    func acceptsSize(width: Int, height: Int) -> Bool {
        width > 0 && height > 0 && height <= maximumHeight && height <= maximumPixels / width
    }

    mutating func append(_ frame: CGImage, requiresReference: Bool = false) -> Update {
        if previousSamples.isEmpty {
            guard acceptsSize(width: frame.width, height: frame.height) else { return .full }
            guard let samples = Self.samples(frame) else { return .rejected }
            previousSamples = samples
            snapshot.append(frame)
            return .accepted
        }
        guard frame.width == snapshot.width,
            previousSamples.count == min(192, frame.width) * frame.height * 4,
            let samples = Self.samples(frame)
        else { return .rejected }
        let overlap = ScrollShotOverlap(previous: previousSamples, current: samples, height: frame.height)
        if overlap.matches(displacement: 0) { return .unchanged }
        guard !requiresReference, let alignment = overlap.align(knownFooter: footer) else { return .rejected }
        let displacement = alignment.displacement
        guard acceptsSize(width: frame.width, height: snapshot.height + displacement) else { return .full }

        let height = displacement + alignment.footer
        let newRows = CGRect(x: 0, y: frame.height - height, width: frame.width, height: height)
        guard let strip = frame.cropping(to: newRows),
            let storage = ScrollShotImage.canvas(width: frame.width, height: height)
        else { return .full }
        storage.draw(strip, in: CGRect(x: 0, y: 0, width: frame.width, height: height))
        guard let compact = storage.makeImage(), snapshot.replaceTail(alignment.footer, with: compact)
        else { return .full }
        previousSamples = samples
        footer = alignment.footer
        return .accepted
    }

    private static func samples(_ image: CGImage) -> [UInt8]? {
        let width = min(192, image.width)
        var bytes = [UInt8](repeating: 0, count: width * image.height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer in
            guard
                let context = ScrollShotImage.canvas(
                    width: width, height: image.height,
                    data: buffer.baseAddress)
            else { return false }
            context.interpolationQuality = .none
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: image.height))
            return true
        }
        return drawn ? bytes : nil
    }
}
