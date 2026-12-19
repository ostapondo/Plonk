import AppKit

@MainActor
final class ShotWindowCaptureBatch {
    enum Outcome {
        case captured(ShotPlacedBitmap)
        case failed(closed: Set<CGWindowID>)
    }

    typealias Capture = (CGWindowID, @escaping (NSImage?) -> Void) -> Process?

    private let capture: Capture
    private let closedWindows: (Set<CGWindowID>) -> Set<CGWindowID>
    private let entries: [ShotWindowTargets.Entry]
    private var completion: ((Outcome) -> Void)?
    private var process: Process?
    private var layers: [ShotPlacedBitmap] = []

    init(entries: [ShotWindowTargets.Entry],
         closedWindows: @escaping (Set<CGWindowID>) -> Set<CGWindowID> = WindowServer.closedWindows,
         capture: @escaping Capture = { ScreenshotManager.captureWindow($0, includingShadow: true, completion: $1) }) {
        self.entries = entries
        self.closedWindows = closedWindows
        self.capture = capture
    }

    private var closed: Set<CGWindowID> { closedWindows(Set(entries.map(\.id))) }

    func start(completion: @escaping (Outcome) -> Void) {
        self.completion = completion
        let closed = self.closed
        guard closed.isEmpty else { return finish(.failed(closed: closed)) }
        captureNext()
    }

    func cancel() {
        completion = nil
        if let process, process.isRunning { process.terminate() }
        process = nil
    }

    private func captureNext() {
        guard completion != nil else { return }
        guard layers.count < entries.count else { return compose() }
        let entry = entries[layers.count]
        process = capture(entry.id) { [weak self] image in
            guard let self, completion != nil else { return }
            process = nil
            guard let bitmap = ShotBitmap(capture: image) else {
                return finish(.failed(closed: closed))
            }
            layers.append(ShotPlacedBitmap(bitmap: bitmap, frame: entry.bounds))
            captureNext()
        }
    }

    private func compose() {
        let layers = layers
        DispatchQueue.global(qos: .userInitiated).async {
            // Preserve alpha until all shadow-bearing layers have been drawn, then flatten once.
            let result = ShotPlacedBitmap.composite(layers.map { .layer($0.bitmap, windowBounds: $0.frame) })
            DispatchQueue.main.async { [weak self] in
                guard let self, completion != nil else { return }
                let closed = self.closed
                if let result, closed.isEmpty { finish(.captured(result)) }
                else { finish(.failed(closed: closed)) }
            }
        }
    }

    private func finish(_ result: Outcome) {
        let callback = completion
        completion = nil
        callback?(result)
    }
}
