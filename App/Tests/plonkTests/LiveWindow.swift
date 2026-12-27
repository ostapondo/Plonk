import AppKit
import SwiftUI
import Testing

@testable import plonk

/// Photographs a view with real Liquid Glass, which only the window server can
/// draw. A window has to be on screen for that, so this one is put behind every
/// other for less than a second, over a desktop of its own, and only the two of
/// them are in the picture. Nothing of anyone's own screen is read.
@MainActor
enum LiveWindow {
    private typealias Photograph = @convention(c) (CGRect, CFArray, UInt32) -> Unmanaged<CGImage>?

    static func png(of view: some View, size: CGSize, dark: Bool, titled: Bool) async throws -> Data {
        // Left out of the SDK, not out of macOS, and the one way to photograph
        // one's own windows without the Screen Recording permission.
        let symbol = try #require(dlsym(dlopen(nil, RTLD_NOW), "CGWindowListCreateImageFromArray"))
        let photograph = unsafeBitCast(symbol, to: Photograph.self)
        NSApplication.shared.setActivationPolicy(.accessory)

        let window = FrontLookingWindow(
            contentRect: CGRect(origin: CGPoint(x: 80, y: 80), size: size),
            styleMask: titled ? [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView] : .borderless,
            backing: .buffered, defer: false)
        prepare(window, dark: dark, content: view)
        if titled {
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            TrafficLights.inset(in: window)
        } else {
            window.hasShadow = true
        }
        let desk = NSWindow(
            contentRect: window.frame.insetBy(dx: -40, dy: -40), styleMask: .borderless, backing: .buffered,
            defer: false)
        prepare(desk, dark: dark, content: Desk())
        window.orderBack(nil)
        desk.orderBack(nil)
        defer {
            window.orderOut(nil)
            desk.orderOut(nil)
        }
        let places = (window.frame, desk.frame)
        for _ in 0..<4 {
            // A window manager may have moved them, and Plonk is one.
            window.setFrame(places.0, display: true)
            desk.setFrame(places.1, display: true)
            CATransaction.flush()
            try await Task.sleep(for: .milliseconds(180))
        }
        var ids = [window, desk].map { UnsafeRawPointer(bitPattern: UInt($0.windowNumber)) }
        let list = try #require(CFArrayCreate(nil, &ids, ids.count, nil))
        // Measured down from the top of the first screen, unlike AppKit.
        let top = try #require(NSScreen.screens.first).frame.maxY - places.1.maxY
        let bounds = CGRect(origin: CGPoint(x: places.1.minX, y: top), size: places.1.size)
        let image = try #require(photograph(bounds, list, 0)?.takeRetainedValue())
        return try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
    }

    private static func prepare(_ window: NSWindow, dark: Bool, content: some View) {
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.animationBehavior = .none
        window.setAccessibilitySubrole(.unknown)
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.contentView = NSHostingView(rootView: content)
    }
}

/// Drawn as the active window without taking the keyboard from anyone.
private final class FrontLookingWindow: NSWindow {
    override var isKeyWindow: Bool { true }
    override var isMainWindow: Bool { true }
    @objc(_hasActiveAppearance) func hasActiveAppearance() -> Bool { true }
    @objc(_hasKeyAppearance) func hasKeyAppearance() -> Bool { true }
    @objc(_hasMainAppearance) func hasMainAppearance() -> Bool { true }
}

/// Three flat colours, so it shows what the glass lets through.
private struct Desk: View {
    var body: some View {
        Canvas { context, size in
            func fill(_ points: [(CGFloat, CGFloat)], _ color: Color) {
                var path = Path()
                path.addLines(points.map { CGPoint(x: $0.0 * size.width, y: $0.1 * size.height) })
                path.closeSubpath()
                context.fill(path, with: .color(color))
            }
            fill([(0, 0), (1, 0), (1, 1), (0, 1)], Color(red: 0.86, green: 0.855, blue: 0.835))
            fill([(0, 0.19), (0.62, 0.62), (0.62, 1), (0, 1)], Color(red: 0.43, green: 0.22, blue: 0.17))
            fill([(1, 0.34), (0.62, 0.62), (0.62, 1), (1, 1)], Color(red: 0.16, green: 0.33, blue: 0.29))
        }
    }
}
