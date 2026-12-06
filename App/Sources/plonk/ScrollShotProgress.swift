import Foundation

struct ScrollShotProgress {
    enum Phase { case preparing, scrolling, paused, retrying, limit, interrupted, generating }
    enum Interruption { case restoreSelection, keepResult }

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
    var canForwardScroll: Bool { mode == .manual && canOpenModeMenu }
    var canPostAutomatically: Bool { mode == .automatic && phase == .scrolling }
    var canOutput: Bool { canOpenModeMenu || phase == .limit || phase == .interrupted }
    var isCapturing: Bool { phase == .preparing || canOpenModeMenu }

    var status: LocalizedStringResource {
        switch phase {
        case .preparing: .shotScrollPreparing
        case .scrolling where targetMissing: .shotScrollTargetLeft
        case .scrolling: mode == .automatic ? .shotScrollRunning : .shotScrollManual
        case .paused where targetMissing: .shotScrollTargetLeft
        case .paused: .shotScrollPaused
        case .retrying: .shotScrollRetrying
        case .limit: .shotScrollLimit
        case .interrupted: .shotScrollInterrupted
        case .generating: .shotScrollGenerating
        }
    }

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

    func waitsForReference(for update: ScrollShotStitcher.Update) -> Bool {
        (phase == .paused && update != .unchanged)
            || (targetMissing && (update == .accepted || update == .full))
    }

    mutating func receive(_ update: ScrollShotStitcher.Update, attemptedScroll: Bool = false) {
        guard isCapturing else { return }
        if update == .accepted {
            if phase == .preparing { mode = defaultMode }
            phase = .scrolling
            targetMissing = false
            resetAttempts()
            return
        }
        guard phase != .preparing else { return }
        if update == .full {
            phase = .limit
        } else if mode == .automatic {
            receiveAutomatic(update, attemptedScroll: attemptedScroll)
        } else {
            phase = update == .rejected ? .paused : .scrolling
        }
    }

    private mutating func receiveAutomatic(_ update: ScrollShotStitcher.Update, attemptedScroll: Bool) {
        if recoveryChecks > 0 || update == .rejected { recoveryChecks += 1 }
        if update == .rejected {
            // The initial failure starts the retry sequence.
            if phase == .retrying { retryFailures += 1 }
            phase = .retrying
            stalls = 0
        }
        if retryFailures == 3 || recoveryChecks == 8 {
            phase = .retrying
            select(.manual)
        } else if update == .unchanged {
            if phase == .retrying {
                retryFailures = 0
                phase = .scrolling
            } else if attemptedScroll {
                stalls += 1
                if stalls == 3 { select(.manual) }
            }
        }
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
