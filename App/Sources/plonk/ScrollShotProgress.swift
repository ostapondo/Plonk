struct ScrollShotProgress {
    enum Phase { case preparing, scrolling, paused, retrying, bottom, limit, interrupted, generating }
    enum Interruption { case restoreSelection, keepResult }
    enum AutomaticStop: String { case noMovement, unmatched }

    private(set) var phase: Phase = .preparing
    private(set) var mode: ShotScrollMode = .manual
    private let defaultMode: ShotScrollMode
    private var targetMissing = false
    private var stalls = 0
    private var retryFailures = 0
    private var recoveryChecks = 0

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
                          observation: ScrollShotAutoCycle.Observation? = nil) -> AutomaticStop? {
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
        } else {
            phase = update == .rejected ? .paused : .scrolling
        }
        return nil
    }

    private mutating func resolveAutomatic(_ update: ScrollShotStitcher.Update,
                                           observation: ScrollShotAutoCycle.Observation) -> AutomaticStop? {
        if recoveryChecks > 0 || update == .rejected { recoveryChecks += 1 }
        if update == .rejected {
            if observation == .retry { retryFailures += 1 }
            phase = .retrying
            stalls = 0
        }
        if retryFailures >= 3 || recoveryChecks >= 8 {
            phase = .retrying
            select(.manual)
            return .unmatched
        } else if update == .unchanged {
            if observation == .retry {
                retryFailures = 0
                phase = .scrolling
            } else {
                stalls += 1
                if stalls >= 3 {
                    select(.manual)
                    return .noMovement
                }
            }
        }
        return nil
    }

    private mutating func resetAttempts() {
        stalls = 0
        retryFailures = 0
        recoveryChecks = 0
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
