import XCTest
@testable import OuraProtocol

/// The "Sync ring now" hand-off. The invariant under test: whatever ends the ring part of the session, the
/// original device is re-activated, and a restore that is never confirmed is reported rather than hidden.
final class OuraRingSyncMachineTests: XCTestCase {
    private let ring = "oura-AAAA"
    private let whoop = "my-whoop"

    private func started() -> (OuraRingSyncMachine, [OuraRingSyncMachine.Command]) {
        var m = OuraRingSyncMachine()
        let c = m.handle(.begin(ringId: ring, originalActiveId: whoop))
        return (m, c)
    }

    func testBeginSwitchesToRingAndArmsConnectWatchdog() {
        let (m, c) = started()
        XCTAssertEqual(m.stage, .connecting)
        XCTAssertEqual(c, [.setActive(ring), .arm(.connect, m.timeouts.connect)])
        XCTAssertTrue(m.isRunning)
    }

    func testHappyPathSyncsThenRestoresWhoop() {
        var (m, _) = started()
        XCTAssertEqual(m.handle(.ringLink(.connecting)), [])
        XCTAssertEqual(m.handle(.ringLink(.authenticated)), [.disarm(.connect), .arm(.sync, m.timeouts.sync)])
        XCTAssertEqual(m.stage, .syncing)
        let c = m.handle(.ringDrainFinished(completed: true))
        XCTAssertEqual(c, [.disarm(.connect), .disarm(.sync), .setActive(whoop), .arm(.restore, m.timeouts.restoreAttempt)])
        XCTAssertEqual(m.stage, .restoring)
        XCTAssertEqual(m.handle(.activeDeviceChanged(whoop)), [.disarm(.restore)])
        XCTAssertEqual(m.stage, .finished)
        XCTAssertTrue(m.restored)
        XCTAssertFalse(m.restoreFailed)
        XCTAssertEqual(m.outcome, .synced(completed: true))
        XCTAssertTrue(m.statusText.contains("WHOOP is back on"))
    }

    func testEveryRingOutcomeStillRestoresTheOriginalDevice() {
        let endings: [(String, (inout OuraRingSyncMachine) -> [OuraRingSyncMachine.Command])] = [
            ("connect timeout", { $0.handle(.timerFired(.connect)) }),
            ("needs pairing", { $0.handle(.ringNeedsPairing("Ring is in factory reset.")) }),
            ("user cancel", { $0.handle(.cancel) }),
        ]
        for (name, end) in endings {
            var (m, _) = started()
            let cmds = end(&m)
            XCTAssertTrue(cmds.contains(.setActive(whoop)), "\(name) must hand the link back to the WHOOP")
            XCTAssertEqual(m.stage, .restoring, name)
        }
        // Sync-stage endings too.
        for ending in [OuraRingSyncMachine.Event.timerFired(.sync), .ringNeedsPairing("x"), .cancel, .ringDrainFinished(completed: false)] {
            var (m, _) = started()
            _ = m.handle(.ringLink(.authenticated))
            XCTAssertTrue(m.handle(ending).contains(.setActive(whoop)), "\(ending)")
            XCTAssertEqual(m.stage, .restoring)
        }
    }

    func testRestoreIsRetriedThenReportedAsFailedNotHidden() {
        var (m, _) = started()
        _ = m.handle(.timerFired(.connect))
        XCTAssertEqual(m.restoreAttempts, 1)
        var reissued = 0
        while m.stage == .restoring {
            let c = m.handle(.timerFired(.restore))
            if c.contains(.setActive(whoop)) { reissued += 1 }
        }
        XCTAssertEqual(reissued, m.timeouts.maxRestoreAttempts - 1)
        XCTAssertEqual(m.stage, .finished)
        XCTAssertTrue(m.restoreFailed)
        XCTAssertTrue(m.statusText.contains("couldn't switch back automatically"))
    }

    func testLateRestoreConfirmationAfterARetryStillSucceeds() {
        var (m, _) = started()
        _ = m.handle(.timerFired(.connect))
        _ = m.handle(.timerFired(.restore))
        XCTAssertEqual(m.restoreAttempts, 2)
        _ = m.handle(.activeDeviceChanged(whoop))
        XCTAssertTrue(m.restored)
        XCTAssertFalse(m.restoreFailed)
    }

    func testStaleTimersAndEventsAreIgnored() {
        var (m, _) = started()
        _ = m.handle(.ringLink(.authenticated))
        XCTAssertEqual(m.handle(.timerFired(.connect)), [], "connect timer firing after auth is stale")
        XCTAssertEqual(m.stage, .syncing)
        _ = m.handle(.ringDrainFinished(completed: true))
        XCTAssertEqual(m.handle(.ringDrainFinished(completed: true)), [], "a second drain event after the restore began")
        XCTAssertEqual(m.handle(.timerFired(.sync)), [])
        XCTAssertEqual(m.handle(.cancel), [], "cancel during restore cannot abort the restore")
        XCTAssertEqual(m.stage, .restoring)
    }

    func testCannotStartTwiceWhileRunning() {
        var (m, _) = started()
        XCTAssertEqual(m.handle(.begin(ringId: "other", originalActiveId: ring)), [])
        XCTAssertEqual(m.ringId, ring)
    }

    func testRingAlreadyActiveHasNothingToPauseOrRestore() {
        var m = OuraRingSyncMachine()
        let c = m.handle(.begin(ringId: ring, originalActiveId: ring))
        XCTAssertEqual(c, [.arm(.connect, m.timeouts.connect)], "no setActive: the ring is already the source")
        _ = m.handle(.ringLink(.authenticated))
        let end = m.handle(.ringDrainFinished(completed: true))
        XCTAssertFalse(end.contains { if case .setActive = $0 { return true } else { return false } })
        XCTAssertEqual(m.stage, .finished)
        XCTAssertFalse(m.restoreFailed)
    }

    func testUserSwitchingDeviceMidSessionEndsItAndStillRestores() {
        var (m, _) = started()
        let c = m.handle(.activeDeviceChanged("some-other-strap"))
        XCTAssertEqual(m.outcome, .ringUnavailable)
        XCTAssertTrue(c.contains(.setActive(whoop)))
    }

    func testOriginalDeviceActiveEventDuringConnectIsNotAFailure() {
        // Switching to the ring republishes the active id; seeing the ring id (or the original, before the
        // switch lands) must not end the session.
        var (m, _) = started()
        XCTAssertEqual(m.handle(.activeDeviceChanged(ring)), [])
        XCTAssertEqual(m.handle(.activeDeviceChanged(whoop)), [], "a replayed original id is not a takeover")
        XCTAssertEqual(m.stage, .connecting)
    }

    func testNothingActiveBeforeMeansNothingToRestore() {
        var m = OuraRingSyncMachine()
        _ = m.handle(.begin(ringId: ring, originalActiveId: nil))
        _ = m.handle(.ringLink(.authenticated))
        _ = m.handle(.ringDrainFinished(completed: true))
        XCTAssertEqual(m.stage, .finished)
        XCTAssertFalse(m.restoreFailed)
    }

    func testRegistryRefusingTheRingSwitchReportsUnavailableAndKeepsWhoop() {
        var (m, _) = started()
        let c = m.handle(.ringSwitchFailed)
        XCTAssertEqual(m.outcome, .ringUnavailable)
        XCTAssertTrue(c.contains(.setActive(whoop)))
        XCTAssertEqual(m.handle(.activeDeviceChanged(whoop)), [.disarm(.restore)])
        XCTAssertTrue(m.statusText.contains("WHOOP is unchanged"))
    }
}
