import CoreGraphics

struct ShotMosaic: Equatable {
    let blockSize: Int
    /// The committed rectangle in original-image pixels. A draft still uses its gesture points.
    var rect: CGRect?
}
