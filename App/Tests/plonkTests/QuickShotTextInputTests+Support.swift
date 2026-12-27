import AppKit
import Testing

@testable import plonk

extension QuickShotTextInputTests {

    func makeWindow(fixed: Bool, annotation: ShotAnnotationState) throws -> QuickShotWindow {
        _ = NSApplication.shared
        let frame = CGRect(x: 0, y: 0, width: 900, height: 650)
        let context = try #require(
            CGContext(
                data: nil, width: 900, height: 650, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let bitmap = ShotBitmap(image: try #require(context.makeImage()), displaySize: frame.size)
        let window = QuickShotWindow(
            frame: frame, visibleFrame: frame, bitmap: bitmap,
            previewFrame: fixed ? frame : nil, model: AppModel(), annotation: annotation)
        window.makeFirstResponder(window.canvas)
        if !fixed { window.canvas.select(CGRect(x: 200, y: 120, width: 380, height: 250)) }
        return window
    }

    func mouse(_ type: NSEvent.EventType, at point: CGPoint, in canvas: NSView, window: NSWindow) throws
        -> NSEvent
    {
        try #require(
            NSEvent.mouseEvent(
                with: type, location: canvas.convert(point, to: nil), modifierFlags: [],
                timestamp: 0, windowNumber: window.windowNumber, context: nil,
                eventNumber: 0, clickCount: 1, pressure: 1))
    }

    func key(_ characters: String, code: Int, window: NSWindow, flags: NSEvent.ModifierFlags = []) throws
        -> NSEvent
    {
        try #require(
            NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
                windowNumber: window.windowNumber, context: nil, characters: characters,
                charactersIgnoringModifiers: characters, isARepeat: false, keyCode: UInt16(code)))
    }
}
