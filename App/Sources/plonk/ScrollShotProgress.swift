struct ScrollShotProgress {
    enum Phase { case preparing, scrolling, paused, retrying, bottom, limit, interrupted, generating }
    enum Interruption { case restoreSelection, keepResult }
    enum Stop: String { case unmatched }

    private(set) var phase: Phase = .preparing
    private(set) var mode: ShotScrollMode = .manual
    private let defaultMode: ShotScrollMode
    private var targetMissing = false
    private var retryFailures = 0
    private var rejectedChecks = 0

    init(defaultMode: ShotScrollMode = .manual) {
        self.defaultMode = defaultMode
    }

    var canOpenModeMenu: Bool { phase == .scrolling || phase == .paused || phase == .retrying }
    var canPassManualScroll: Bool { mode == .manual && canOpenModeMenu }
    var canPostAutomatically: Bool { mode == .automatic && phase == .scrolling }
    var canOutput: Bool { canOpenModeMenu || phase == .bottom || phase == .limit || phase == .interrupted }
    var isCapturing: Bool { phase == .preparing || canOpenModeMenu }
    var requiresReference: Bool { phase == .paused || targetMissing }

    func canSwitch(to desired: ShotScrollMode) -> Bool {
        canOpenModeMenu && (desired == .manual || phase != .paused)
    }

    mutating func select(_ desired: ShotScrollMode) {
        guard mode != desired, canSwitch(to: desired) else { return }
        mode = desired
        if phase == .retrying { phase = .paused }
        targetMissing = false
        resetAttempts()
    }

    mutating func targetLeft() {
        select(.manual)
        targetMissing = true
    }

    mutating func resumedManualInput() {
        targetMissing = false
    }

    mutating func reachBottom() {
        guard phase == .scrolling else { return }
        phase = .bottom
    }

    @discardableResult
    mutating func receive(_ update: ScrollShotStitcher.Update,
                          observation: ScrollShotAutoCycle.Observation? = nil) -> Stop? {
        guard isCapturing, mode == .manual || observation != nil else { return nil }
        if update == .accepted {
            if phase == .preparing { mode = defaultMode }
            phase = .scrolling
            targetMissing = false
            resetAttempts()
            return nil
        }
        guard phase != .preparing else { return nil }
        if update == .full {
            phase = .limit
        } else if let observation {
            return resolveAutomatic(update, observation: observation)
        } else if update == .rejected {
            // Manual input pauses silently otherwise: the preview just stops growing.
            defer { phase = .paused }
            return phase == .paused ? nil : .unmatched
        } else {
            phase = .scrolling
        }
        return nil
    }

    private mutating func resolveAutomatic(_ update: ScrollShotStitcher.Update,
                                           observation: ScrollShotAutoCycle.Observation) -> Stop? {
        if update == .rejected {
            rejectedChecks += 1
            if observation == .retry { retryFailures += 1 }
            phase = .retrying
            if retryFailures >= 3 || rejectedChecks >= 8 {
                select(.manual)
                return .unmatched
            }
        } else if update == .unchanged, observation == .retry {
            retryFailures = 0
            phase = .scrolling
        }
        return nil
    }

    private mutating func resetAttempts() {
        retryFailures = 0
        rejectedChecks = 0
    }

    mutating func interrupt() -> Interruption {
        if phase == .preparing { return .restoreSelection }
        if isCapturing { phase = .interrupted }
        return .keepResult
    }

    mutating func beginOutput() -> Bool {
        guard canOutput else { return false }
        phase = .generating
        return true
    }
}
