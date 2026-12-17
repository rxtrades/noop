import XCTest
import StrandAnalytics
import WhoopStore
@testable import Strand

final class WhoopleDayScoresTests: XCTestCase {
    private func row(
        _ day: String,
        sleepMin: Double? = nil,
        recovery: Double? = nil,
        strain: Double? = nil,
        hrv: Double? = nil
    ) -> DailyMetric {
        DailyMetric(
            day: day,
            totalSleepMin: sleepMin,
            efficiency: nil,
            deepMin: nil,
            remMin: nil,
            lightMin: nil,
            disturbances: nil,
            restingHr: nil,
            avgHrv: hrv,
            recovery: recovery,
            strain: strain,
            exerciseCount: nil
        )
    }

    func testTodayWithFullBankedNightUsesTodayWithoutCarry() {
        let days = [
            row("2026-12-14", sleepMin: 420, recovery: 55, strain: 8),
            row("2026-12-15", sleepMin: 460, recovery: 72, strain: 11, hrv: 48),
        ]
        let snap = WhoopleDayScores.resolve(
            days: days,
            today: days[1],
            todayKey: "2026-12-15",
            demo: nil
        )
        XCTAssertFalse(snap.sleepCarriedForward)
        XCTAssertFalse(snap.recoveryCarriedForward)
        XCTAssertEqual(snap.sleepContextCaps, "TODAY")
        XCTAssertNotNil(snap.sleepPerf)
        XCTAssertEqual(snap.recovery, 72)
        XCTAssertEqual(snap.strain, 11)
    }

    func testTodayEmptySleepCarriesLastBankedNight() {
        let days = [
            row("2026-12-13", sleepMin: 400, recovery: 40),
            row("2026-12-14", sleepMin: 430, recovery: 60, hrv: 44),
            row("2026-12-15"),
        ]
        let snap = WhoopleDayScores.resolve(
            days: days,
            today: days[2],
            todayKey: "2026-12-15",
            demo: nil
        )
        XCTAssertTrue(snap.sleepCarriedForward)
        XCTAssertEqual(snap.sleepDay?.day, "2026-12-14")
        XCTAssertEqual(snap.sleepContextCaps, "LAST NIGHT")
        XCTAssertNotNil(snap.sleepPerf)
    }

    func testRecoveryCarriesFromLastVitalsWhenTodayMissing() {
        let days = [
            row("2026-12-14", sleepMin: 420, recovery: 66, hrv: 50),
            row("2026-12-15", sleepMin: 0, strain: 4),
        ]
        let snap = WhoopleDayScores.resolve(
            days: days,
            today: days[1],
            todayKey: "2026-12-15",
            demo: nil
        )
        XCTAssertTrue(snap.recoveryCarriedForward)
        XCTAssertEqual(snap.recovery, 66)
        XCTAssertEqual(snap.recoveryContextCaps, "LAST NIGHT")
    }

    func testStrainTodayOnlyEvenWhenSleepCarried() {
        let days = [
            row("2026-12-14", sleepMin: 420, recovery: 55, strain: 14),
            row("2026-12-15"),
        ]
        let snap = WhoopleDayScores.resolve(
            days: days,
            today: days[1],
            todayKey: "2026-12-15",
            demo: nil
        )
        XCTAssertTrue(snap.sleepCarriedForward)
        XCTAssertNil(snap.strain)
    }

    func testDemoValuesCentralized() {
        let demo = WhoopleDayScores.DemoRingValues(sleepPct: 83, recoveryPct: 67, strain: 17.3)
        let snap = WhoopleDayScores.resolve(days: [], today: nil, todayKey: "2026-12-15", demo: demo)
        XCTAssertEqual(snap.sleepPerf, 83)
        XCTAssertEqual(snap.recovery, 67)
        XCTAssertEqual(snap.strain, 17.3)
    }

    func testNothingBankedYieldsNilScores() {
        let snap = WhoopleDayScores.resolve(
            days: [row("2026-12-15")],
            today: row("2026-12-15"),
            todayKey: "2026-12-15",
            demo: nil
        )
        XCTAssertNil(snap.sleepPerf)
        XCTAssertNil(snap.recovery)
        XCTAssertNil(snap.strain)
    }
}