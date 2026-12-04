import SwiftUI

struct MeasureSlider: NSViewRepresentable {
    let title: LocalizedStringResource
    let range: ClosedRange<Int>
    let value: Int
    let willClick: () -> Void
    let begin: () -> Void
    let move: (Int) -> Void
    let end: (Int) -> Void

    func makeNSView(context: Context) -> Control { Control() }

    func updateNSView(_ slider: Control, context: Context) {
        slider.setAccessibilityLabel(String(localized: title))
        slider.minValue = Double(range.lowerBound)
        slider.maxValue = Double(range.upperBound)
        slider.willClick = willClick
        slider.begin = begin
        slider.move = move
        slider.end = end
        if !slider.isTracking { slider.integerValue = value.clamped(to: range) }
    }

    final class Control: NSSlider {
        private(set) var isTracking = false
        private var mouseMonitor: Any?
        var willClick: () -> Void = {}
        var begin: () -> Void = {}
        var move: (Int) -> Void = { _ in }
        var end: (Int) -> Void = { _ in }

        init() {
            super.init(frame: .zero)
            controlSize = .small
            isContinuous = true
            target = self
            action = #selector(changed)
        }

        required init?(coder: NSCoder) { nil }

        override func viewWillMove(toWindow newWindow: NSWindow?) {
            if let mouseMonitor { NSEvent.removeMonitor(mouseMonitor) }
            mouseMonitor = nil
            super.viewWillMove(toWindow: newWindow)
            guard newWindow != nil else { return }
            // The window may end text editing while dispatching the click to the slider.
            mouseMonitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
                if let self, let window, event.window === window, isEnabled, !isHiddenOrHasHiddenAncestor,
                   visibleRect.contains(convert(event.locationInWindow, from: nil)) {
                    willClick()
                }
                return event
            }
        }

        deinit {
            if let mouseMonitor { NSEvent.removeMonitor(mouseMonitor) }
        }

        override func mouseDown(with event: NSEvent) {
            isTracking = true
            begin()
            super.mouseDown(with: event)
            isTracking = false
            end(reading)
        }

        @objc private func changed() {
            if isTracking {
                move(reading)
            } else {
                begin()
                end(reading)
            }
        }

        private var reading: Int { Int(doubleValue.rounded()) }
    }
}
