package com.noop.oura

/**
 * The "Sync ring now" session: briefly make an Oura ring the active device, let it drain its history,
 * then hand the live link back to whichever device was active before (normally the WHOOP).
 *
 * Kotlin twin of the Swift `OuraRingSyncMachine`. Pure decision table: the caller owns timers and the
 * registry, feeds events in, and executes the returned commands.
 *
 * THE ONE INVARIANT: once a session has switched away from the original device, EVERY path ends in the
 * `restoring` stage, which re-activates the original device and keeps retrying (bounded) until the
 * registry confirms it.
 */
class OuraRingSyncMachine(
    val timeouts: Timeouts = Timeouts(),
) {
    data class Timeouts(
        /** Ring link up + auth OK. */
        val connect: Double = 45.0,
        /** auth OK → the first finished history drain. */
        val sync: Double = 150.0,
        /** One attempt at getting the original device confirmed active again. */
        val restoreAttempt: Double = 12.0,
        val maxRestoreAttempts: Int = 4,
    )

    enum class Stage { IDLE, CONNECTING, SYNCING, RESTORING, FINISHED }

    enum class LinkPhase { DISCONNECTED, CONNECTING, AUTHENTICATING, AUTHENTICATED }

    sealed class Outcome {
        data class Synced(val completed: Boolean) : Outcome()
        data class NeedsPairing(val why: String) : Outcome()
        data object ConnectTimedOut : Outcome()
        data object SyncTimedOut : Outcome()
        data object Cancelled : Outcome()
        data object RingUnavailable : Outcome()
    }

    enum class TimerKind { CONNECT, SYNC, RESTORE }

    sealed class Event {
        data class Begin(val ringId: String, val originalActiveId: String?) : Event()
        data class RingLink(val phase: LinkPhase) : Event()
        data class RingNeedsPairing(val why: String) : Event()
        data class RingDrainFinished(val completed: Boolean) : Event()
        data class ActiveDeviceChanged(val id: String) : Event()
        data class TimerFired(val kind: TimerKind) : Event()
        data object RingSwitchFailed : Event()
        data object Cancel : Event()
    }

    sealed class Command {
        data class SetActive(val id: String) : Command()
        data class Arm(val kind: TimerKind, val seconds: Double) : Command()
        data class Disarm(val kind: TimerKind) : Command()
    }

    var stage: Stage = Stage.IDLE
        private set
    var outcome: Outcome? = null
        private set
    /** True when the original device is confirmed active again (or there was nothing to restore). */
    var restored: Boolean = false
        private set
    var restoreAttempts: Int = 0
        private set
    var ringId: String? = null
        private set
    var originalActiveId: String? = null
        private set

    val isRunning: Boolean get() = stage != Stage.IDLE && stage != Stage.FINISHED

    /** The restore never got confirmed: the ring may still be the active device. */
    val restoreFailed: Boolean get() = stage == Stage.FINISHED && !restored

    /** Plain-language status for the Devices screen. Twin of Swift `OuraRingSyncMachine.statusText`. */
    val statusText: String
        get() = when (stage) {
            Stage.IDLE -> ""
            Stage.CONNECTING -> "Pausing WHOOP · connecting to your ring…"
            Stage.SYNCING -> "Syncing ring history…"
            Stage.RESTORING -> "Switching back to your WHOOP…"
            Stage.FINISHED -> when {
                restoreFailed ->
                    "Ring sync ended, but couldn't switch back automatically. Open Other Devices and tap Make active on your WHOOP."
                else -> when (val why = outcome) {
                    is Outcome.Synced ->
                        if (why.completed) "Ring synced. WHOOP is back on."
                        else "Ring partly synced (more history waits for next time). WHOOP is back on."
                    is Outcome.NeedsPairing -> "Ring needs pairing: ${why.why} WHOOP is back on."
                    Outcome.ConnectTimedOut ->
                        "Couldn't reach the ring in time. Keep it close and charged. WHOOP is back on."
                    Outcome.SyncTimedOut -> "Ring sync took too long and was stopped. WHOOP is back on."
                    Outcome.Cancelled -> "Ring sync cancelled. WHOOP is back on."
                    Outcome.RingUnavailable -> "Couldn't switch to the ring. WHOOP is unchanged."
                    null -> ""
                }
            }
        }

    /** Feed one event; returns the commands the caller must execute, in order. Twin of Swift `OuraRingSyncMachine.handle`. */
    fun handle(event: Event): List<Command> {
        when (event) {
            is Event.Begin -> {
                if (isRunning) return emptyList()
                stage = Stage.IDLE
                outcome = null
                restored = false
                restoreAttempts = 0
                ringId = event.ringId
                originalActiveId = event.originalActiveId
                if (event.originalActiveId == event.ringId) {
                    restored = true
                    stage = Stage.CONNECTING
                    return listOf(Command.Arm(TimerKind.CONNECT, timeouts.connect))
                }
                stage = Stage.CONNECTING
                return listOf(
                    Command.SetActive(event.ringId),
                    Command.Arm(TimerKind.CONNECT, timeouts.connect),
                )
            }
            is Event.RingLink -> {
                if (stage != Stage.CONNECTING || event.phase != LinkPhase.AUTHENTICATED) return emptyList()
                stage = Stage.SYNCING
                return listOf(Command.Disarm(TimerKind.CONNECT), Command.Arm(TimerKind.SYNC, timeouts.sync))
            }
            is Event.RingNeedsPairing -> {
                if (stage != Stage.CONNECTING && stage != Stage.SYNCING) return emptyList()
                return conclude(Outcome.NeedsPairing(event.why))
            }
            is Event.RingDrainFinished -> {
                if (stage != Stage.SYNCING) return emptyList()
                return conclude(Outcome.Synced(event.completed))
            }
            is Event.TimerFired -> return when {
                event.kind == TimerKind.CONNECT && stage == Stage.CONNECTING -> conclude(Outcome.ConnectTimedOut)
                event.kind == TimerKind.SYNC && stage == Stage.SYNCING -> conclude(Outcome.SyncTimedOut)
                event.kind == TimerKind.RESTORE && stage == Stage.RESTORING -> retryRestore()
                else -> emptyList()
            }
            Event.RingSwitchFailed -> {
                if (stage != Stage.CONNECTING) return emptyList()
                return conclude(Outcome.RingUnavailable)
            }
            Event.Cancel -> {
                if (stage != Stage.CONNECTING && stage != Stage.SYNCING) return emptyList()
                return conclude(Outcome.Cancelled)
            }
            is Event.ActiveDeviceChanged -> return when (stage) {
                Stage.RESTORING -> {
                    val target = originalActiveId
                    if (target != null && event.id == target) {
                        stage = Stage.FINISHED
                        restored = true
                        listOf(Command.Disarm(TimerKind.RESTORE))
                    } else {
                        emptyList()
                    }
                }
                Stage.CONNECTING, Stage.SYNCING -> {
                    val ring = ringId
                    if (ring != null && event.id != ring && event.id != originalActiveId) {
                        conclude(Outcome.RingUnavailable)
                    } else {
                        emptyList()
                    }
                }
                else -> emptyList()
            }
        }
    }

    /** End the ring part with [why] and begin the hand-back. Twin of Swift `OuraRingSyncMachine.conclude`. */
    private fun conclude(why: Outcome): List<Command> {
        outcome = why
        val cmds = mutableListOf<Command>(Command.Disarm(TimerKind.CONNECT), Command.Disarm(TimerKind.SYNC))
        val target = originalActiveId
        if (target == null || target == ringId) {
            stage = Stage.FINISHED
            restored = true
            return cmds
        }
        stage = Stage.RESTORING
        restoreAttempts = 1
        cmds += Command.SetActive(target)
        cmds += Command.Arm(TimerKind.RESTORE, timeouts.restoreAttempt)
        return cmds
    }

    /** Twin of Swift `OuraRingSyncMachine.retryRestore`. */
    private fun retryRestore(): List<Command> {
        val target = originalActiveId
        if (target == null) {
            stage = Stage.FINISHED
            return emptyList()
        }
        if (restoreAttempts >= timeouts.maxRestoreAttempts) {
            stage = Stage.FINISHED
            restored = false
            return emptyList()
        }
        restoreAttempts += 1
        return listOf(
            Command.SetActive(target),
            Command.Arm(TimerKind.RESTORE, timeouts.restoreAttempt),
        )
    }
}
