import AppKit
import Testing

@testable import plonk

@MainActor
struct ShotWindowCaptureBatchTests {
    private let entries = [CGWindowID(7), 8].map {
        ShotWindowTargets.Entry(id: $0, bounds: CGRect(x: 0, y: 0, width: 40, height: 40), isSelectable: true)
    }

    @Test func aClosedWindowRejectsTheEntireBatch() {
        let batch = ShotWindowCaptureBatch(entries: entries, closedWindows: { _ in [8] }) { _, _ in
            Issue.record("A partial batch must not start")
            return nil
        }
        var failed: Set<CGWindowID>?
        batch.start { if case .failed(let ids) = $0 { failed = ids } }
        #expect(failed == [8])
    }

    @Test func secondCaptureFailureDiscardsTheFirstImage() throws {
        var requests: [CGWindowID] = []
        let image = try makeImage()
        let batch = ShotWindowCaptureBatch(entries: entries, closedWindows: { _ in [] }) { id, reply in
            requests.append(id)
            reply(id == 7 ? image : nil)
            return nil
        }
        var failed = false
        batch.start { if case .failed = $0 { failed = true } }
        #expect(requests == [7, 8])
        #expect(failed)
    }

    @Test func cancellationDiscardsLateResults() throws {
        var callback: ((NSImage?) -> Void)?
        let batch = ShotWindowCaptureBatch(entries: entries, closedWindows: { _ in [] }) { _, reply in
            callback = reply
            return nil
        }
        batch.start { _ in Issue.record("Cancelled capture delivered a result") }
        let late = try #require(callback)
        callback = nil
        batch.cancel()
        late(try makeImage())
        #expect(callback == nil)
    }

    private func makeImage() throws -> NSImage {
        let context = try #require(ShotBitmap.whiteBackgroundContext(width: 40, height: 40))
        let bitmap = ShotBitmap(image: try #require(context.makeImage()), displaySize: entries[0].bounds.size)
        return try #require(bitmap.crop(entries[0].bounds))
    }
}
