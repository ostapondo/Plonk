struct ScrollShotProgress {
    enum Phase { case preparing, scrolling, paused, limit, interrupted, generating }
    enum Interruption { case restoreSelection, keepResult }

    private(set) var phase: Phase = .preparing
    var canForwardScroll: Bool { phase == .scrolling || phase == .paused }
    var canOutput: Bool { canForwardScroll || phase == .limit || phase == .interrupted }
    var isCapturing: Bool { phase == .preparing || canForwardScroll }

    mutating func receive(_ update: ScrollShotStitcher.Update) {
        guard isCapturing else { return }
        switch update {
        case .accepted: phase = .scrolling
        case .unchanged where phase == .paused: phase = .scrolling
        case .rejected where canForwardScroll: phase = .paused
        case .full where canForwardScroll: phase = .limit
        default: break
        }
    }

    mutating func interrupt() -> Interruption {
        if phase == .preparing { return .restoreSelection }
        if canForwardScroll { phase = .interrupted }
        return .keepResult
    }

    mutating func beginOutput() -> Bool {
        guard canOutput else { return false }
        phase = .generating
        return true
    }
}
