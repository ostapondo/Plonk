import AppKit

final class QuickShotAspectLock: NSButton {
    private let invoke: () -> Void
    var isLocked = false {
        didSet {
            guard isLocked != oldValue else { return }
            image = isLocked ? Self.closedLock : Self.openLock
            setAccessibilityValue(NSNumber(value: isLocked))
        }
    }

    init(invoke: @escaping () -> Void) {
        self.invoke = invoke
        super.init(frame: .zero)
        let label = String(localized: .shotSelectionLock)
        imagePosition = .imageOnly
        imageScaling = .scaleNone
        isBordered = false
        contentTintColor = .white
        image = Self.openLock
        if let cell = cell as? NSButtonCell {
            cell.highlightsBy = []
            cell.showsStateBy = []
        }
        toolTip = label
        setAccessibilityLabel(label)
        setAccessibilityValue(NSNumber(value: false))
        target = self
        action = #selector(activate)
    }

    required init?(coder: NSCoder) { nil }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .pointingHand)
    }

    @objc private func activate() { invoke() }

    private static let openLock = ShotIcons.load("AspectRatioUnlock", templateSide: 12)
    private static let closedLock = ShotIcons.load("AspectRatioLock", templateSide: 12)
}
