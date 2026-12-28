package com.noop.oura

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** Mirrors OuraRingSyncMachineTests.swift: every ending restores the original device. */
class OuraRingSyncMachineTest {
    private val ring = "oura-AAAA"
    private val whoop = "my-whoop"

    private fun started(): OuraRingSyncMachine {
        val m = OuraRingSyncMachine()
        m.handle(OuraRingSyncMachine.Event.Begin(ring, whoop))
        return m
    }

    @Test fun beginSwitchesToRingAndArmsConnectWatchdog() {
        val m = OuraRingSyncMachine()
        val c = m.handle(OuraRingSyncMachine.Event.Begin(ring, whoop))
        assertEquals(OuraRingSyncMachine.Stage.CONNECTING, m.stage)
        assertEquals(
            listOf(
                OuraRingSyncMachine.Command.SetActive(ring),
                OuraRingSyncMachine.Command.Arm(OuraRingSyncMachine.TimerKind.CONNECT, m.timeouts.connect),
            ),
            c,
        )
        assertTrue(m.isRunning)
    }

    @Test fun happyPathSyncsThenRestoresWhoop() {
        val m = started()
        assertEquals(emptyList<OuraRingSyncMachine.Command>(), m.handle(OuraRingSyncMachine.Event.RingLink(OuraRingSyncMachine.LinkPhase.CONNECTING)))
        assertEquals(
            listOf(
                OuraRingSyncMachine.Command.Disarm(OuraRingSyncMachine.TimerKind.CONNECT),
                OuraRingSyncMachine.Command.Arm(OuraRingSyncMachine.TimerKind.SYNC, m.timeouts.sync),
            ),
            m.handle(OuraRingSyncMachine.Event.RingLink(OuraRingSyncMachine.LinkPhase.AUTHENTICATED)),
        )
        assertEquals(OuraRingSyncMachine.Stage.SYNCING, m.stage)
        val c = m.handle(OuraRingSyncMachine.Event.RingDrainFinished(true))
        assertEquals(
            listOf(
                OuraRingSyncMachine.Command.Disarm(OuraRingSyncMachine.TimerKind.CONNECT),
                OuraRingSyncMachine.Command.Disarm(OuraRingSyncMachine.TimerKind.SYNC),
                OuraRingSyncMachine.Command.SetActive(whoop),
                OuraRingSyncMachine.Command.Arm(OuraRingSyncMachine.TimerKind.RESTORE, m.timeouts.restoreAttempt),
            ),
            c,
        )
        assertEquals(OuraRingSyncMachine.Stage.RESTORING, m.stage)
        assertEquals(
            listOf(OuraRingSyncMachine.Command.Disarm(OuraRingSyncMachine.TimerKind.RESTORE)),
            m.handle(OuraRingSyncMachine.Event.ActiveDeviceChanged(whoop)),
        )
        assertEquals(OuraRingSyncMachine.Stage.FINISHED, m.stage)
        assertTrue(m.restored)
        assertFalse(m.restoreFailed)
        assertEquals(OuraRingSyncMachine.Outcome.Synced(true), m.outcome)
        assertTrue(m.statusText.contains("WHOOP is back on"))
    }

    @Test fun restoreIsRetriedThenReportedAsFailedNotHidden() {
        val m = started()
        m.handle(OuraRingSyncMachine.Event.TimerFired(OuraRingSyncMachine.TimerKind.CONNECT))
        assertEquals(1, m.restoreAttempts)
        var reissued = 0
        while (m.stage == OuraRingSyncMachine.Stage.RESTORING) {
            val c = m.handle(OuraRingSyncMachine.Event.TimerFired(OuraRingSyncMachine.TimerKind.RESTORE))
            if (c.contains(OuraRingSyncMachine.Command.SetActive(whoop))) reissued += 1
        }
        assertEquals(m.timeouts.maxRestoreAttempts - 1, reissued)
        assertEquals(OuraRingSyncMachine.Stage.FINISHED, m.stage)
        assertTrue(m.restoreFailed)
        assertTrue(m.statusText.contains("couldn't switch back automatically"))
    }

    @Test fun ringAlreadyActiveHasNothingToPauseOrRestore() {
        val m = OuraRingSyncMachine()
        val c = m.handle(OuraRingSyncMachine.Event.Begin(ring, ring))
        assertEquals(
            listOf(OuraRingSyncMachine.Command.Arm(OuraRingSyncMachine.TimerKind.CONNECT, m.timeouts.connect)),
            c,
        )
        m.handle(OuraRingSyncMachine.Event.RingLink(OuraRingSyncMachine.LinkPhase.AUTHENTICATED))
        val end = m.handle(OuraRingSyncMachine.Event.RingDrainFinished(true))
        assertFalse(end.any { it is OuraRingSyncMachine.Command.SetActive })
        assertEquals(OuraRingSyncMachine.Stage.FINISHED, m.stage)
        assertFalse(m.restoreFailed)
    }

    @Test fun registryRefusingTheRingSwitchReportsUnavailableAndKeepsWhoop() {
        val m = started()
        val c = m.handle(OuraRingSyncMachine.Event.RingSwitchFailed)
        assertEquals(OuraRingSyncMachine.Outcome.RingUnavailable, m.outcome)
        assertTrue(c.contains(OuraRingSyncMachine.Command.SetActive(whoop)))
        assertEquals(
            listOf(OuraRingSyncMachine.Command.Disarm(OuraRingSyncMachine.TimerKind.RESTORE)),
            m.handle(OuraRingSyncMachine.Event.ActiveDeviceChanged(whoop)),
        )
        assertTrue(m.statusText.contains("WHOOP is unchanged"))
    }
}
