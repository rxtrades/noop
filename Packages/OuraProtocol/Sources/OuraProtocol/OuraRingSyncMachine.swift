import Foundation

/// The "Sync ring now" session: briefly make an Oura ring the active device, let it drain its history, then
/// hand the live link back to whichever device was active before (normally the WHOOP).
///
/// NOOP runs exactly ONE live BLE source at a time, so reading the ring means pausing the WHOOP. This type
/// is the pure decision table for that hand-off, so it can be unit-tested without CoreBluetooth, a registry
/// or a clock. The app-layer controller owns the real timers and the registry; it feeds events in and
/// executes the returned commands.
///
/// THE ONE INVARIANT: once a session has switched away from the original device, EVERY path ends in the
/// `restoring` stage, which re-activates the original device and keeps retrying (bounded) until the
/// registry confirms it. Success, ring failure, "needs pairing", a connect timeout, a sync timeout and the
/// user cancelling all take the same exit, so there is no path that leaves the ring active by accident.
public struct OuraRingSyncMachine: Equatable, Sendable {

    public struct Timeouts: Equatable, Sendable {
        /// Ring link up + `auth OK`. A healthy connect is a few seconds; the auth watchdog (#2304) already
        /// escalates an unanswered nonce at 10 s, so 45 s leaves room for a scan + two escalations.
        public var connect: TimeInterval = 45
        /// `auth OK` → the first finished history drain. A cold pull of several days is the long case.
        public var sync: TimeInterval = 150
        /// One attempt at getting the original device confirmed active again.
        public var restoreAttempt: TimeInterval = 12
        public var maxRestoreAttempts: Int = 4
        public init() {}
    }

    public enum Stage: Equatable, Sendable {
        case idle
        /// Ring was made active; waiting for the link to come up and authenticate.
        case connecting
        /// Authenticated; waiting for the history drain to finish.
        case syncing
        /// Handing the link back to the original device.
        case restoring
        case finished
    }

    public enum LinkPhase: Equatable, Sendable {
        case disconnected, connecting, authenticating, authenticated
    }

    /// Why the ring part ended. Always followed by the restore.
    public enum Outcome: Equatable, Sendable {
        /// `completed == false`: the drain stopped early (deadline / backlog); the banked cursor resumes it.
        case synced(completed: Bool)
        case needsPairing(String)
        case connectTimedOut
        case syncTimedOut
        case cancelled
        /// The ring never became the active device (registry refused / no such ring).
        case ringUnavailable
    }

    public enum TimerKind: Equatable, Sendable { case connect, sync, restore }

    public enum Event: Equatable, Sendable {
        /// `originalActiveId` is the device to hand back to (nil if nothing was active).
        case begin(ringId: String, originalActiveId: String?)
        case ringLink(LinkPhase)
        case ringNeedsPairing(String)
        /// One history drain finished on the ring (`completed` = reached `bytes_left 0`).
        case ringDrainFinished(completed: Bool)
        /// The registry's active device changed (or was re-read).
        case activeDeviceChanged(String)
        case timerFired(TimerKind)
        /// The registry did not make the ring active after `.setActive(ring)` (store refused / ring removed).
        case ringSwitchFailed
        case cancel
    }

    public enum Command: Equatable, Sendable {
        case setActive(String)
        case arm(TimerKind, TimeInterval)
        case disarm(TimerKind)
    }

    public private(set) var stage: Stage = .idle
    public private(set) var outcome: Outcome?
    /// True when the original device is confirmed active again (or there was nothing to restore).
    public private(set) var restored = false
    public private(set) var restoreAttempts = 0
    public private(set) var ringId: String?
    public private(set) var originalActiveId: String?
    public let timeouts: Timeouts

    public init(timeouts: Timeouts = Timeouts()) { self.timeouts = timeouts }

    public var isRunning: Bool { stage != .idle && stage != .finished }

    /// The restore never got confirmed: the ring may still be the active device. The UI must say so.
    public var restoreFailed: Bool { stage == .finished && !restored }

    /// Plain-language status for the Devices screen.
    public var statusText: String {
        switch stage {
        case .idle: return ""
        case .connecting: return "Pausing WHOOP · connecting to your ring…"
        case .syncing: return "Syncing ring history…"
        case .restoring: return "Switching back to your WHOOP…"
        case .finished:
            if restoreFailed {
                return "Ring sync ended, but couldn't switch back automatically. Open Other Devices and tap Make active on your WHOOP."
            }
            switch outcome {
            case .synced(let completed)?:
                return completed ? "Ring synced. WHOOP is back on."
                                 : "Ring partly synced (more history waits for next time). WHOOP is back on."
            case .needsPairing(let why)?:
                return "Ring needs pairing: \(why) WHOOP is back on."
            case .connectTimedOut?:
                return "Couldn't reach the ring in time. Keep it close and charged. WHOOP is back on."
            case .syncTimedOut?:
                return "Ring sync took too long and was stopped. WHOOP is back on."
            case .cancelled?:
                return "Ring sync cancelled. WHOOP is back on."
            case .ringUnavailable?:
                return "Couldn't switch to the ring. WHOOP is unchanged."
            case nil:
                return ""
            }
        }
    }

    /// Feed one event; returns the commands the caller must execute, in order.
    public mutating func handle(_ event: Event) -> [Command] {
        switch event {
        case .begin(let ring, let original):
            guard !isRunning else { return [] }
            self = OuraRingSyncMachine(timeouts: timeouts)
            ringId = ring
            originalActiveId = original
            if original == ring {
                // The ring is already the active device (the user switched manually): no WHOOP to pause,
                // nothing to hand back. Just wait for the link and the drain.
                restored = true
                stage = .connecting
                return [.arm(.connect, timeouts.connect)]
            }
            stage = .connecting
            return [.setActive(ring), .arm(.connect, timeouts.connect)]

        case .ringLink(let phase):
            guard stage == .connecting, phase == .authenticated else { return [] }
            stage = .syncing
            return [.disarm(.connect), .arm(.sync, timeouts.sync)]

        case .ringNeedsPairing(let why):
            guard stage == .connecting || stage == .syncing else { return [] }
            return conclude(.needsPairing(why))

        case .ringDrainFinished(let completed):
            guard stage == .syncing else { return [] }
            return conclude(.synced(completed: completed))

        case .timerFired(let kind):
            switch (kind, stage) {
            case (.connect, .connecting): return conclude(.connectTimedOut)
            case (.sync, .syncing): return conclude(.syncTimedOut)
            case (.restore, .restoring): return retryRestore()
            default: return []
            }

        case .ringSwitchFailed:
            guard stage == .connecting else { return [] }
            return conclude(.ringUnavailable)

        case .cancel:
            guard stage == .connecting || stage == .syncing else { return [] }
            return conclude(.cancelled)

        case .activeDeviceChanged(let id):
            switch stage {
            case .restoring:
                if let target = originalActiveId, id == target {
                    stage = .finished
                    restored = true
                    return [.disarm(.restore)]
                }
                return []
            case .connecting, .syncing:
                // Something else took the active slot mid-session (the user switched device by hand). The
                // ring is no longer the source we're waiting on: finish up and let the restore run.
                // The ring id and the original id are both expected here (the registry re-publishes around the
                // switch); only a THIRD device taking the slot ends the session.
                if let ring = ringId, id != ring, id != originalActiveId { return conclude(.ringUnavailable) }
                return []
            default:
                return []
            }
        }
    }

    // MARK: - Private

    /// End the ring part with `why` and begin the hand-back.
    private mutating func conclude(_ why: Outcome) -> [Command] {
        outcome = why
        var cmds: [Command] = [.disarm(.connect), .disarm(.sync)]
        guard let target = originalActiveId, target != ringId else {
            // Nothing to hand back to (the ring was already active, or no device was active before).
            stage = .finished
            restored = true
            return cmds
        }
        stage = .restoring
        restoreAttempts = 1
        cmds += [.setActive(target), .arm(.restore, timeouts.restoreAttempt)]
        return cmds
    }

    private mutating func retryRestore() -> [Command] {
        guard let target = originalActiveId else { stage = .finished; return [] }
        if restoreAttempts >= timeouts.maxRestoreAttempts {
            stage = .finished
            restored = false
            return []
        }
        restoreAttempts += 1
        return [.setActive(target), .arm(.restore, timeouts.restoreAttempt)]
    }
}
