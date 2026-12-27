import Carbon.HIToolbox
import Foundation

// Driving the panel from the keyboard: arrows and Tab move a ring, Return or
// Space presses what it is on, a digit sends the window to that zone. Kept by
// hand rather than left to SwiftUI, whose buttons only take part in Tab when
// Keyboard Navigation is switched on for the whole Mac.

enum StatusPanelKey: Equatable {
    case left, right, up, down, next, previous
    case press, close
    case digit(Int)

    init?(code: Int, characters: String?, shift: Bool) {
        switch code {
        case kVK_LeftArrow: self = .left
        case kVK_RightArrow: self = .right
        case kVK_UpArrow: self = .up
        case kVK_DownArrow: self = .down
        case kVK_Tab: self = shift ? .previous : .next
        case kVK_Return, kVK_ANSI_KeypadEnter, kVK_Space: self = .press
        case kVK_Escape: self = .close
        default:
            guard let digit = characters.flatMap({ Int($0) }), (1...9).contains(digit) else { return nil }
            self = .digit(digit)
        }
    }
}

extension StatusPanelContent {
    /// How many zone sets sit side by side.
    static let setsPerRow = 6

    /// Everything that can be pressed, in the rows it is drawn in.
    var rows: [[StatusPanelItem]] {
        var rows: [[StatusPanelItem]] = grants.map { [.grant($0)] }
        if let zones {
            if canSend { rows.append(zones.zones.indices.map { .zone($0) }) }
            let sets = zones.sets.map { StatusPanelItem.zoneSet($0.name) }
            rows += stride(from: 0, to: sets.count, by: Self.setsPerRow).map {
                Array(sets[$0..<min($0 + Self.setsPerRow, sets.count)])
            }
        }
        rows += workspaces.map { [.workspace($0.name)] }
        rows.append(tiles.map { .tile($0) })
        return rows.filter { !$0.isEmpty }
    }

    /// Where the ring goes from `item`. Nothing is ringed until a key asks,
    /// and the first one lands on the near end of the panel.
    func item(from item: StatusPanelItem?, moving key: StatusPanelKey) -> StatusPanelItem? {
        let rows = rows
        let flat = rows.flatMap { $0 }
        guard !flat.isEmpty else { return nil }
        guard let item, let place = flat.firstIndex(of: item),
            let row = rows.firstIndex(where: { $0.contains(item) }),
            let column = rows[row].firstIndex(of: item)
        else {
            return key == .up || key == .previous ? flat.last : flat.first
        }
        switch key {
        case .left: return rows[row][max(column - 1, 0)]
        case .right: return rows[row][min(column + 1, rows[row].count - 1)]
        case .up, .down:
            let other = rows[(row + (key == .up ? -1 : 1)).clamped(to: 0...(rows.count - 1))]
            return other[min(column, other.count - 1)]
        case .next: return flat[(place + 1) % flat.count]
        case .previous: return flat[(place + flat.count - 1) % flat.count]
        case .press, .close, .digit: return item
        }
    }
}
