import XCTest
@testable import StrandAnalytics
import WhoopProtocol

/// Tests for SedentaryDetector — the pure core of the inactivity reminder. The detection tests mirror
/// the Android ActivityDetectorTest; the decision tests cover the live-path guard (fires after the
/// threshold; not inside cooldown; not outside active hours; resets on movement; respects the toggle).
/// Fixtures are IDENTICAL to SedentaryDetectorTest.kt so the two engines prove byte-identical output.
final class SedentaryDetectorTests: XCTestCase {

    // Cadence ~3 s (close to real offload data) so the 240 s smoothing window behaves realistically.
    private let cad = 3

    /// A sample at second `sec` with gravity (x, 0, 1).
    private func gravS(_ sec: Int, _ x: Double) -> GravitySample {
        GravitySample(ts: sec, x: x, y: 0, z: 1)
    }

    // ── Detection (ActivityDetector parity) ───────────────────────────────────

    func testEmptyOrSingle_yieldsNothing() {
        XCTAssertTrue(SedentaryDetector.detectSedentaryBouts([]).isEmpty)
        XCTAssertTrue(SedentaryDetector.detectSedentaryBouts([gravS(0, 0)]).isEmpty)
    }

    func testSittingThenWalking_yieldsOneBoutEndingAtTheWalk() {
        var g: [GravitySample] = []
        var t = 0
        // 30 min "sitting": tiny wrist motion (~0.02 g deltas) — below the move threshold.
        while t <= 30 * 60 { g.append(gravS(t, (t / cad) % 2 == 0 ? 0.0 : 0.02)); t += cad }
        // then 8 min "walking": large sustained deltas (~0.5 g) — above the threshold.
        while t <= 38 * 60 { g.append(gravS(t, (t / cad) % 2 == 0 ? 0.0 : 0.5)); t += cad }

        let bouts = SedentaryDetector.detectSedentaryBouts(g)
        XCTAssertEqual(bouts.count, 1)
        XCTAssertEqual(bouts[0].start, 0)
        // Bout ends shortly after the sit→walk boundary (the smoothed signal takes ~1–2 min to cross).
        XCTAssertTrue(bouts[0].end >= 27 * 60 && bouts[0].end <= 34 * 60,
                      "bout should end ~30min, got \(bouts[0].end / 60)")
    }

    func testIsolatedReachesDoNotFragmentIt() {
        // Mostly tiny motion with two isolated big "reaches" — the smoothed signal averages them down,
        // so the sedentary bout stays whole (reaching for coffee shouldn't reset the timer).
        var g: [GravitySample] = []
        var t = 0
        while t <= 30 * 60 {
            let reach = (t == 10 * 60 || t == 20 * 60)
            g.append(gravS(t, reach ? 1.0 : ((t / cad) % 2 == 0 ? 0.0 : 0.02)))
            t += cad
        }
        XCTAssertEqual(SedentaryDetector.detectSedentaryBouts(g).count, 1,
                       "isolated reaches shouldn't fragment the sedentary bout")
    }

    func testContinuousWalking_yieldsNothing() {
        var g: [GravitySample] = []
        var t = 0
        while t <= 30 * 60 { g.append(gravS(t, (t / cad) % 2 == 0 ? 0.0 : 0.5)); t += cad }
        XCTAssertTrue(SedentaryDetector.detectSedentaryBouts(g).isEmpty,
                      "continuous walking is never sedentary")
    }

    func testShortStretchUnderMinMinutes_dropped() {
        // ~10 min sitting then walking → under the 15-min detector default → no bout.
        var g: [GravitySample] = []
        var t = 0
        while t <= 10 * 60 { g.append(gravS(t, (t / cad) % 2 == 0 ? 0.0 : 0.02)); t += cad }
        while t <= 20 * 60 { g.append(gravS(t, (t / cad) % 2 == 0 ? 0.0 : 0.5)); t += cad }
        XCTAssertTrue(SedentaryDetector.detectSedentaryBouts(g).isEmpty,
                      "a <15min stretch shouldn't count")
    }

    // ── Pure time helpers (InactivityPrefs parity) ────────────────────────────

    // epochSec for `hour:min` local when tz offset is 0.
    private func atLocal(_ hour: Int, _ min: Int = 0) -> Int { hour * 3600 + min * 60 }

    func testLocalMinuteOfDay_mapsInstantToLocalMinute() {
        XCTAssertEqual(SedentaryDetector.localMinuteOfDay(atLocal(8), tzOffsetSec: 0), 8 * 60)
        XCTAssertEqual(SedentaryDetector.localMinuteOfDay(atLocal(14), tzOffsetSec: 0), 14 * 60)
        // A UTC 08:00 instant in UTC+1 reads as 09:00 local.
        XCTAssertEqual(SedentaryDetector.localMinuteOfDay(atLocal(8), tzOffsetSec: 3600), 9 * 60)
        // Negative offset wraps correctly (UTC 00:30 in UTC-1 → 23:30 the previous local day).
        XCTAssertEqual(SedentaryDetector.localMinuteOfDay(atLocal(0, 30), tzOffsetSec: -3600), 23 * 60 + 30)
    }

    func testWindowContains_handlesWrapAround() {
        // 9–17 straight window.
        XCTAssertTrue(SedentaryDetector.windowContains(14 * 60, startMin: 9 * 60, endMin: 17 * 60))
        XCTAssertFalse(SedentaryDetector.windowContains(8 * 60, startMin: 9 * 60, endMin: 17 * 60))
        // 22:00–07:00 window (crosses midnight): 23:00 inside, 10:00 outside.
        XCTAssertTrue(SedentaryDetector.windowContains(23 * 60, startMin: 22 * 60, endMin: 7 * 60))
        XCTAssertFalse(SedentaryDetector.windowContains(10 * 60, startMin: 22 * 60, endMin: 7 * 60))
    }

    // ── Decision / live-path guard ─────────────────────────────────────────────

    // The current sitting bout is "current": its end equals the newest sample, so newest-end == 0 ≤ maxGapS.
    func testFiresAfterIdleThreshold() {
        // 30 min of pure sitting → a single ≥15-min bout ending at the newest sample (still seated).
        var sit: [GravitySample] = []
        var t = 0
        while t <= 30 * 60 { sit.append(gravS(t, (t / cad) % 2 == 0 ? 0.0 : 0.02)); t += cad }
        let newest = sit.map { $0.ts }.max()!
        let cfg = SedentaryConfig(enabled: true, notificationsMasterOn: true,
                                  thresholdMinutes: 15, reNudgeMinutes: 30, buzzLoops: 3,
                                  activeHoursEnabled: false, quietHoursEnabled: false, onlyWhenWorn: false)
        let d = SedentaryDetector.evaluate(sit, state: .initial, config: cfg,
                                           worn: true, nowSec: newest, tzOffsetSec: 0)
        XCTAssertTrue(d.shouldBuzz, "a 30-min current sedentary bout past the 15-min threshold should buzz")
        XCTAssertEqual(d.buzzLoops, 3)
        XCTAssertEqual(d.nextState.lastBuzzAt, newest)
        XCTAssertEqual(d.nextState.lastBuzzedBoutStart, 0)
        XCTAssertEqual(d.nextState.lastProcessedGravityTs, newest)
    }

    func testDoesNotFireUnderThreshold() {
        // 10 min sitting < 15-min threshold → no bout → no buzz.
        var sit: [GravitySample] = []
        var t = 0
        while t <= 10 * 60 { sit.append(gravS(t, (t / cad) % 2 == 0 ? 0.0 : 0.02)); t += cad }
        let newest = sit.map { $0.ts }.max()!
        let cfg = SedentaryConfig(enabled: true, notificationsMasterOn: true,
                                  thresholdMinutes: 15, activeHoursEnabled: false,
                                  quietHoursEnabled: false, onlyWhenWorn: false)
        let d = SedentaryDetector.evaluate(sit, state: .initial, config: cfg,
                                           worn: true, nowSec: newest, tzOffsetSec: 0)
        XCTAssertFalse(d.shouldBuzz)
    }

    func testDoesNotFireInsideCooldown() {
        // Same continuing bout buzzed 10 min ago; re-nudge is 30 min → still in cooldown → no buzz.
        var sit: [GravitySample] = []
        var t = 0
        while t <= 30 * 60 { sit.append(gravS(t, (t / cad) % 2 == 0 ? 0.0 : 0.02)); t += cad }
        let newest = sit.map { $0.ts }.max()!
        let cfg = SedentaryConfig(enabled: true, notificationsMasterOn: true,
                                  thresholdMinutes: 15, reNudgeMinutes: 30,
                                  activeHoursEnabled: false, quietHoursEnabled: false, onlyWhenWorn: false)
        // Last buzz 10 min before now, for THIS bout (start 0 ≤ lastBuzzedBoutEnd, so it "continues").
        let prior = SedentaryState(lastProcessedGravityTs: 0, lastBuzzAt: newest - 10 * 60,
                                   lastBuzzedBoutStart: 0, lastBuzzedBoutEnd: newest)
        let d = SedentaryDetector.evaluate(sit, state: prior, config: cfg,
                                           worn: true, nowSec: newest, tzOffsetSec: 0)
        XCTAssertFalse(d.shouldBuzz, "still inside the 30-min re-nudge cooldown")

        // ...but 31 min later the same bout re-nudges.
        let later = SedentaryState(lastProcessedGravityTs: 0, lastBuzzAt: newest - 31 * 60,
                                   lastBuzzedBoutStart: 0, lastBuzzedBoutEnd: newest)
        let d2 = SedentaryDetector.evaluate(sit, state: later, config: cfg,
                                            worn: true, nowSec: newest, tzOffsetSec: 0)
        XCTAssertTrue(d2.shouldBuzz, "past the re-nudge cadence the continuing bout buzzes again")
    }

    func testDoesNotFireOutsideActiveHours() {
        // A 30-min bout whose end maps to 08:00 local; active window is 09:00–17:00 → excluded.
        // Anchor the window so the bout end == 08:00. Sitting starts at 07:30, ends 08:00.
        let base = atLocal(7, 30)
        var sit: [GravitySample] = []
        var t = base
        while t <= base + 30 * 60 { sit.append(gravS(t, ((t - base) / cad) % 2 == 0 ? 0.0 : 0.02)); t += cad }
        let newest = sit.map { $0.ts }.max()! // == 08:00 local
        let cfg = SedentaryConfig(enabled: true, notificationsMasterOn: true,
                                  thresholdMinutes: 15, activeHoursEnabled: true,
                                  activeStartMinutes: 9 * 60, activeEndMinutes: 17 * 60,
                                  quietHoursEnabled: false, onlyWhenWorn: false)
        let d = SedentaryDetector.evaluate(sit, state: .initial, config: cfg,
                                           worn: true, nowSec: newest, tzOffsetSec: 0)
        XCTAssertFalse(d.shouldBuzz, "a bout ending 08:00 is outside the 09:00–17:00 active window")

        // Same shape anchored to 14:00 IS inside the window → buzzes.
        let base2 = atLocal(13, 30)
        var sit2: [GravitySample] = []
        var t2 = base2
        while t2 <= base2 + 30 * 60 { sit2.append(gravS(t2, ((t2 - base2) / cad) % 2 == 0 ? 0.0 : 0.02)); t2 += cad }
        let newest2 = sit2.map { $0.ts }.max()! // == 14:00 local
        let d2 = SedentaryDetector.evaluate(sit2, state: .initial, config: cfg,
                                            worn: true, nowSec: newest2, tzOffsetSec: 0)
        XCTAssertTrue(d2.shouldBuzz, "a bout ending 14:00 is inside the active window")
    }

    func testResetsOnDetectedMovement() {
        // The bout ended (the user walked), so its end is far behind the newest sample → not current.
        // 30 min sitting then 10 min walking; newest is at the end of the walk, bout end ~30 min, gap
        // (newest - boutEnd) ~10 min > maxGapS? maxGapS is 20 min, so we use a longer walk to exceed it.
        var g: [GravitySample] = []
        var t = 0
        while t <= 30 * 60 { g.append(gravS(t, (t / cad) % 2 == 0 ? 0.0 : 0.02)); t += cad }
        while t <= 55 * 60 { g.append(gravS(t, (t / cad) % 2 == 0 ? 0.0 : 0.5)); t += cad } // 25-min walk > 20-min maxGapS
        let newest = g.map { $0.ts }.max()!
        let cfg = SedentaryConfig(enabled: true, notificationsMasterOn: true,
                                  thresholdMinutes: 15, activeHoursEnabled: false,
                                  quietHoursEnabled: false, onlyWhenWorn: false)
        let d = SedentaryDetector.evaluate(g, state: .initial, config: cfg,
                                           worn: true, nowSec: newest, tzOffsetSec: 0)
        XCTAssertFalse(d.shouldBuzz, "the user got up and walked — the stale bout must not re-buzz")
    }

    func testRespectsDisabledFlag() {
        var sit: [GravitySample] = []
        var t = 0
        while t <= 30 * 60 { sit.append(gravS(t, (t / cad) % 2 == 0 ? 0.0 : 0.02)); t += cad }
        let newest = sit.map { $0.ts }.max()!
        let cfg = SedentaryConfig(enabled: false, notificationsMasterOn: true,
                                  thresholdMinutes: 15, activeHoursEnabled: false,
                                  quietHoursEnabled: false, onlyWhenWorn: false)
        let d = SedentaryDetector.evaluate(sit, state: .initial, config: cfg,
                                           worn: true, nowSec: newest, tzOffsetSec: 0)
        XCTAssertFalse(d.shouldBuzz, "disabled → never buzz")
        XCTAssertEqual(d.nextState, .initial, "disabled leaves state untouched")
    }

    func testRespectsNotificationMasterOff() {
        var sit: [GravitySample] = []
        var t = 0
        while t <= 30 * 60 { sit.append(gravS(t, (t / cad) % 2 == 0 ? 0.0 : 0.02)); t += cad }
        let newest = sit.map { $0.ts }.max()!
        let cfg = SedentaryConfig(enabled: true, notificationsMasterOn: false,
                                  thresholdMinutes: 15, activeHoursEnabled: false,
                                  quietHoursEnabled: false, onlyWhenWorn: false)
        let d = SedentaryDetector.evaluate(sit, state: .initial, config: cfg,
                                           worn: true, nowSec: newest, tzOffsetSec: 0)
        XCTAssertFalse(d.shouldBuzz, "master notification switch off → inert")
    }

    func testRespectsOnlyWhenWorn() {
        var sit: [GravitySample] = []
        var t = 0
        while t <= 30 * 60 { sit.append(gravS(t, (t / cad) % 2 == 0 ? 0.0 : 0.02)); t += cad }
        let newest = sit.map { $0.ts }.max()!
        let cfg = SedentaryConfig(enabled: true, notificationsMasterOn: true,
                                  thresholdMinutes: 15, activeHoursEnabled: false,
                                  quietHoursEnabled: false, onlyWhenWorn: true)
        let d = SedentaryDetector.evaluate(sit, state: .initial, config: cfg,
                                           worn: false, nowSec: newest, tzOffsetSec: 0)
        XCTAssertFalse(d.shouldBuzz, "only-when-worn on + strap off → no buzz")
    }

    func testReplayedOffloadDoesNotReBuzz() {
        // The newest gravity ts hasn't advanced past lastProcessedGravityTs → a no-op (idempotent sync).
        var sit: [GravitySample] = []
        var t = 0
        while t <= 30 * 60 { sit.append(gravS(t, (t / cad) % 2 == 0 ? 0.0 : 0.02)); t += cad }
        let newest = sit.map { $0.ts }.max()!
        let cfg = SedentaryConfig(enabled: true, notificationsMasterOn: true,
                                  thresholdMinutes: 15, activeHoursEnabled: false,
                                  quietHoursEnabled: false, onlyWhenWorn: false)
        let prior = SedentaryState(lastProcessedGravityTs: newest)
        let d = SedentaryDetector.evaluate(sit, state: prior, config: cfg,
                                           worn: true, nowSec: newest, tzOffsetSec: 0)
        XCTAssertFalse(d.shouldBuzz, "a replayed / no-new-rows offload can't re-buzz")
        XCTAssertEqual(d.nextState, prior, "no advance → state unchanged")
    }

    func testNewBoutAfterMovementAlertsImmediately() {
        // A fresh, distinct bout (starts after the last buzzed bout's end) alerts even within the
        // re-nudge window, because it is NOT a continuation.
        var sit: [GravitySample] = []
        var t = 0
        while t <= 30 * 60 { sit.append(gravS(t, (t / cad) % 2 == 0 ? 0.0 : 0.02)); t += cad }
        let newest = sit.map { $0.ts }.max()!
        let cfg = SedentaryConfig(enabled: true, notificationsMasterOn: true,
                                  thresholdMinutes: 15, reNudgeMinutes: 30,
                                  activeHoursEnabled: false, quietHoursEnabled: false, onlyWhenWorn: false)
        // Last buzz was 5 min ago but for a PRIOR bout that ended well before this one started (start 0
        // > lastBuzzedBoutEnd would mean new; here we make the prior bout end negative-relative).
        let prior = SedentaryState(lastProcessedGravityTs: 0, lastBuzzAt: newest - 5 * 60,
                                   lastBuzzedBoutStart: -1000, lastBuzzedBoutEnd: -1) // ended before ts 0
        let d = SedentaryDetector.evaluate(sit, state: prior, config: cfg,
                                           worn: true, nowSec: newest, tzOffsetSec: 0)
        XCTAssertTrue(d.shouldBuzz, "a distinct new bout alerts on its own crossing, ignoring cooldown")
    }

    // ── Seated-alert false-positive fix: confidence gates ─────────────────────
    // 1 Hz fixtures (the real gravity cadence). `sit` = desk-level wrist motion (0.02 g deltas),
    // `walk` = walking-level (0.5 g deltas).

    private func run(_ g: inout [GravitySample], from: Int, to: Int, walking: Bool) {
        var t = from
        while t < to { g.append(gravS(t, t % 2 == 0 ? 0.0 : (walking ? 0.5 : 0.02))); t += 1 }
    }

    private func liveCfg(threshold: Int = 45, quiet: Bool = false) -> SedentaryConfig {
        SedentaryConfig(enabled: true, notificationsMasterOn: true, thresholdMinutes: threshold,
                        activeHoursEnabled: false, quietHoursEnabled: quiet, onlyWhenWorn: false)
    }

    /// Seated since `base` for `mins`, newest sample at base + mins.
    private func sitting(base: Int = 10 * 3600, mins: Int) -> [GravitySample] {
        var g: [GravitySample] = []
        run(&g, from: base, to: base + mins * 60, walking: false)
        return g
    }

    func testSustainedSitting_fires_andSensitivityPresetsChangeWhen() {
        let g = sitting(mins: 50)
        let now = g.last!.ts
        XCTAssertTrue(SedentaryDetector.evaluate(g, state: .initial, config: liveCfg(threshold: 45),
                                                 worn: true, nowSec: now, tzOffsetSec: 0).shouldBuzz)
        let d90 = SedentaryDetector.evaluate(g, state: .initial, config: liveCfg(threshold: 90),
                                             worn: true, nowSec: now, tzOffsetSec: 0)
        XCTAssertFalse(d90.shouldBuzz)
        XCTAssertEqual(d90.suppression, .noQualifyingBout)
        let g35 = sitting(mins: 35)
        XCTAssertTrue(SedentaryDetector.evaluate(g35, state: .initial, config: liveCfg(threshold: 30),
                                                 worn: true, nowSec: g35.last!.ts, tzOffsetSec: 0).shouldBuzz)
        XCTAssertEqual(SedentaryDetector.sensitivityPresetsMinutes, [30, 45, 60, 90])
    }

    func testStaleData_neverFires_evenWhenTheOldBoutWasLong() {
        // An offload backlog lands hours late: the newest sample is 2 h old, so nothing is known about
        // now. (Before the fix this fired "You've been seated".)
        let g = sitting(mins: 60)
        let newest = g.last!.ts
        let d = SedentaryDetector.evaluate(g, state: .initial, config: liveCfg(),
                                           worn: true, nowSec: newest + 2 * 3600, tzOffsetSec: 0)
        XCTAssertFalse(d.shouldBuzz)
        XCTAssertEqual(d.suppression, .staleData)
        XCTAssertEqual(d.nextState.lastProcessedGravityTs, newest, "stale window is consumed, not retried")
        XCTAssertTrue(SedentaryDetector.evaluate(g, state: .initial, config: liveCfg(),
                                                 worn: true, nowSec: newest + 60, tzOffsetSec: 0).shouldBuzz)
    }

    func testMissingData_neverFires() {
        let d = SedentaryDetector.evaluate([], state: .initial, config: liveCfg(),
                                           worn: true, nowSec: 10 * 3600, tzOffsetSec: 0)
        XCTAssertFalse(d.shouldBuzz)
        XCTAssertEqual(d.suppression, .noNewData)
    }

    func testDataHole_isUnknownNotSeated() {
        // 25 min sitting, a 12-min hole (strap out of range), 25 more min: only 25 min of KNOWN stillness.
        var g: [GravitySample] = []
        let base = 10 * 3600
        run(&g, from: base, to: base + 25 * 60, walking: false)
        run(&g, from: base + 37 * 60, to: base + 62 * 60, walking: false)
        let d = SedentaryDetector.evaluate(g, state: .initial, config: liveCfg(),
                                           worn: true, nowSec: g.last!.ts, tzOffsetSec: 0)
        XCTAssertFalse(d.shouldBuzz)
        XCTAssertEqual(d.suppression, .noQualifyingBout)
    }

    func testShortWalkBreaksTheBout() {
        // 35 min sitting, ONE minute of walking, 25 min sitting. The 4-min mean stays under 0.15 g so the
        // legacy detector still calls it one long bout...
        var g: [GravitySample] = []
        let base = 10 * 3600
        run(&g, from: base, to: base + 35 * 60, walking: false)
        run(&g, from: base + 35 * 60, to: base + 36 * 60, walking: true)
        run(&g, from: base + 36 * 60, to: base + 61 * 60, walking: false)
        let legacy = SedentaryDetector.detectSedentaryBouts(g, minMinutes: 45)
        XCTAssertEqual(legacy.count, 1, "legacy detector averages a 1-min walk away")
        // ...but the engine treats the walk as a break: only ~25 min since → no 45-min alert.
        let d = SedentaryDetector.evaluate(g, state: .initial, config: liveCfg(),
                                           worn: true, nowSec: g.last!.ts, tzOffsetSec: 0)
        XCTAssertFalse(d.shouldBuzz, "he got up and walked a minute ago")
    }

    func testIsolatedReachStillDoesNotBreakTheBout() {
        var g = sitting(mins: 50)
        let mid = g.count / 2
        g[mid] = GravitySample(ts: g[mid].ts, x: 1.0, y: 0, z: 1)
        let d = SedentaryDetector.evaluate(g, state: .initial, config: liveCfg(),
                                           worn: true, nowSec: g.last!.ts, tzOffsetSec: 0)
        XCTAssertTrue(d.shouldBuzz)
    }

    func testWalking_neverFires() {
        var g: [GravitySample] = []
        run(&g, from: 10 * 3600, to: 10 * 3600 + 60 * 60, walking: true)
        XCTAssertFalse(SedentaryDetector.evaluate(g, state: .initial, config: liveCfg(),
                                                  worn: true, nowSec: g.last!.ts, tzOffsetSec: 0).shouldBuzz)
    }

    func testPhoneSteps_vetoTheAlert_andResetTheClock() {
        let g = sitting(mins: 60)
        let now = g.last!.ts
        let d = SedentaryDetector.evaluate(g, state: .initial, config: liveCfg(),
                                           worn: true, nowSec: now, tzOffsetSec: 0, recentPhoneSteps: 120)
        XCTAssertFalse(d.shouldBuzz)
        XCTAssertEqual(d.suppression, .phoneMovement)
        XCTAssertEqual(d.nextState.lastPhoneMovementAt, now)

        // 15 min later the strap still reads "still" but the stretch only counts from the phone-confirmed walk.
        var g2 = g
        run(&g2, from: now, to: now + 15 * 60, walking: false)
        let later = SedentaryDetector.evaluate(g2, state: d.nextState, config: liveCfg(),
                                               worn: true, nowSec: g2.last!.ts, tzOffsetSec: 0, recentPhoneSteps: 0)
        XCTAssertFalse(later.shouldBuzz)
        XCTAssertEqual(later.suppression, .noQualifyingBout)

        // Genuinely seated another 40 min → fires, and the bout starts at the walk.
        var g3 = g2
        run(&g3, from: g2.last!.ts, to: g2.last!.ts + 40 * 60, walking: false)
        let fires = SedentaryDetector.evaluate(g3, state: later.nextState, config: liveCfg(),
                                               worn: true, nowSec: g3.last!.ts, tzOffsetSec: 0, recentPhoneSteps: 3)
        XCTAssertTrue(fires.shouldBuzz)
        XCTAssertEqual(fires.bout?.start, now)
    }

    func testNoPhoneReading_isNotAVeto() {
        let g = sitting(mins: 60)
        XCTAssertTrue(SedentaryDetector.evaluate(g, state: .initial, config: liveCfg(), worn: true,
                                                 nowSec: g.last!.ts, tzOffsetSec: 0,
                                                 recentPhoneSteps: nil).shouldBuzz,
                      "no pedometer access must not silence a real strap-confirmed stretch")
    }

    func testQuietHours_suppressAtNight_allowInDay() {
        let night = sitting(base: 22 * 3600, mins: 60)   // 22:00 → 23:00 local (tz 0)
        let dn = SedentaryDetector.evaluate(night, state: .initial, config: liveCfg(quiet: true),
                                            worn: true, nowSec: night.last!.ts, tzOffsetSec: 0)
        XCTAssertFalse(dn.shouldBuzz)
        XCTAssertEqual(dn.suppression, .gated)
        let day = sitting(base: 13 * 3600, mins: 60)
        XCTAssertTrue(SedentaryDetector.evaluate(day, state: .initial, config: liveCfg(quiet: true),
                                                 worn: true, nowSec: day.last!.ts, tzOffsetSec: 0).shouldBuzz)
    }

    func testQuietHours_checkedAtNowToo() {
        // The bout ENDED at 21:55 (before quiet), the decision lands at 22:10 → quiet applies to now.
        let g = sitting(base: 20 * 3600 + 50 * 60, mins: 65)   // 20:50 → 21:55
        let d = SedentaryDetector.evaluate(g, state: .initial, config: liveCfg(quiet: true),
                                           worn: true, nowSec: 21 * 3600 + 56 * 60 + 14 * 60, tzOffsetSec: 0)
        XCTAssertFalse(d.shouldBuzz)
    }
}
