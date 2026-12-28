package com.noop.ui

import android.content.SharedPreferences
import com.noop.ble.OuraLiveSource
import com.noop.oura.OuraRingSyncMachine
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

/**
 * Devices-screen driver for the bounded "Sync ring now" session.
 *
 * The decision table is [OuraRingSyncMachine]. This class owns the side effects: switching the active
 * device, arming the connect / sync / restore timers, and feeding link and pairing events back in.
 * The id to hand back is stored before the switch and cleared only after the registry confirms the
 * original device is active again, so leaving the screen mid-session can still restore on the next visit.
 *
 * Android does not yet publish a history-drain completion count, so a session that authenticates ends
 * on the sync timer and then hands the link back. The timeout copy says the sync was stopped.
 */
class OuraRingSyncController(
    private val scope: CoroutineScope,
    private val setActive: suspend (String) -> Unit,
    private val activeId: suspend () -> String?,
    private val prefs: SharedPreferences,
) {
    private val machine = OuraRingSyncMachine()
    private val timers = mutableMapOf<OuraRingSyncMachine.TimerKind, Job>()
    private val inbox = ArrayDeque<OuraRingSyncMachine.Event>()
    private val pump = Mutex()

    private val _isRunning = MutableStateFlow(false)
    val isRunning: StateFlow<Boolean> = _isRunning.asStateFlow()
    private val _statusText = MutableStateFlow("")
    val statusText: StateFlow<String> = _statusText.asStateFlow()

    fun onLinkPhase(phase: OuraLiveSource.LinkPhase) {
        val mapped = when (phase) {
            OuraLiveSource.LinkPhase.DISCONNECTED -> OuraRingSyncMachine.LinkPhase.DISCONNECTED
            OuraLiveSource.LinkPhase.CONNECTING -> OuraRingSyncMachine.LinkPhase.CONNECTING
            OuraLiveSource.LinkPhase.AUTHENTICATING -> OuraRingSyncMachine.LinkPhase.AUTHENTICATING
            OuraLiveSource.LinkPhase.AUTHENTICATED -> OuraRingSyncMachine.LinkPhase.AUTHENTICATED
        }
        send(OuraRingSyncMachine.Event.RingLink(mapped))
    }

    fun onNeedsPairing(why: String?) {
        if (!why.isNullOrBlank()) send(OuraRingSyncMachine.Event.RingNeedsPairing(why))
    }

    fun onActiveDeviceChanged(id: String?) {
        if (id != null) send(OuraRingSyncMachine.Event.ActiveDeviceChanged(id))
    }

    fun start(ringId: String, originalActiveId: String?) {
        if (machine.isRunning) return
        if (originalActiveId != null && originalActiveId != ringId) {
            prefs.edit().putString(PENDING_RESTORE_KEY, originalActiveId).apply()
        }
        send(OuraRingSyncMachine.Event.Begin(ringId, originalActiveId))
    }

    fun cancel() {
        send(OuraRingSyncMachine.Event.Cancel)
    }

    /** If a previous session was interrupted, put the original device back. */
    fun recoverInterruptedSession() {
        if (machine.isRunning) return
        val pending = prefs.getString(PENDING_RESTORE_KEY, null) ?: return
        scope.launch {
            val current = activeId()
            if (current != pending) setActive(pending)
            if (activeId() == pending) prefs.edit().remove(PENDING_RESTORE_KEY).apply()
        }
    }

    private fun send(event: OuraRingSyncMachine.Event) {
        scope.launch {
            pump.withLock {
                inbox.addLast(event)
                while (inbox.isNotEmpty()) {
                    val next = inbox.removeFirst()
                    val commands = machine.handle(next)
                    for (command in commands) execute(command)
                    publish()
                }
            }
        }
    }

    private suspend fun execute(command: OuraRingSyncMachine.Command) {
        when (command) {
            is OuraRingSyncMachine.Command.SetActive -> {
                setActive(command.id)
                val now = activeId()
                if (now == command.id) {
                    inbox.addLast(OuraRingSyncMachine.Event.ActiveDeviceChanged(command.id))
                } else if (command.id == machine.ringId) {
                    inbox.addLast(OuraRingSyncMachine.Event.RingSwitchFailed)
                }
            }
            is OuraRingSyncMachine.Command.Arm -> {
                timers.remove(command.kind)?.cancel()
                timers[command.kind] = scope.launch {
                    delay((command.seconds * 1000).toLong())
                    send(OuraRingSyncMachine.Event.TimerFired(command.kind))
                }
            }
            is OuraRingSyncMachine.Command.Disarm -> {
                timers.remove(command.kind)?.cancel()
            }
        }
    }

    private fun publish() {
        _isRunning.value = machine.isRunning
        _statusText.value = machine.statusText
        if (machine.stage == OuraRingSyncMachine.Stage.FINISHED && machine.restored) {
            prefs.edit().remove(PENDING_RESTORE_KEY).apply()
        }
    }

    companion object {
        const val PENDING_RESTORE_KEY = "noop.ouraSync.pendingRestoreDeviceId"
    }
}
