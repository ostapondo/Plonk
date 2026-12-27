import AppKit

enum NumberInputStep {
    static func amount(for event: NSEvent, includesHorizontal: Bool = false) -> Int? {
        let modifiers = event.modifierFlags.intersection([.shift, .control, .option, .command])
        guard modifiers.isEmpty || modifiers == .shift else { return nil }

        let direction: Int
        switch event.keyCode {
        case 126: direction = 1  // Up
        case 125: direction = -1  // Down
        case 124 where includesHorizontal: direction = 1  // Right
        case 123 where includesHorizontal: direction = -1  // Left
        default: return nil
        }
        return direction * (modifiers == .shift ? 10 : 1)
    }
}
