import XCTest
import WhoopStore
@testable import Strand

/// Pure-logic tests for the Whoople cleanup pass: daily briefing rules, sleep planner (need / debt /
/// bedtime), streaks and records, health-monitor range, recovery contributors, trend ranges, the
/// journal-impact lock gate and the Get-set-up checklist. None of this touches UI or the database.
final class WhoopleLogicTests: XCTestCase {

    // MARK: Day keys

    func testDayKeyOffsetsCrossMonthAndYear() {
        XCTAssertEqual(WhoopleDays.key("2026-03-01", offset: -1), "2026-02-28")
        XCTAssertEqual(WhoopleDays.key("2026-01-01", offset: -1), "2025-12-31")
        XCTAssertEqual(WhoopleDays.key("2026-11-28", offset: 3), "2026-12-01")
    }

    // MARK: Briefing

    private func inputs(_ r: Double?, hrv: Double? = nil, sleep: Double? = nil, debt: Double? = nil)
        -> WhoopleBriefing.Inputs {
        .init(recovery: r, hrvPctVsBaseline: hrv, sleepPerformance: sleep, sleepDebtMin: debt)
    }

    func testBriefingVerdictBoundaries() {
        XCTAssertEqual(WhoopleBriefing.make(inputs(67)).verdict, .primed)
        XCTAssertEqual(WhoopleBriefing.make(inputs(66.9)).verdict, .moderate)
        XCTAssertEqual(WhoopleBriefing.make(inputs(34)).verdict, .moderate)
        XCTAssertEqual(WhoopleBriefing.make(inputs(33.9)).verdict, .rest)
        XCTAssertEqual(WhoopleBriefing.make(inputs(nil)).verdict, .building)
    }

    func testBriefingStrainTargetScalesWithVerdict() throws {
        let primed = WhoopleBriefing.make(inputs(80))
        let rest = WhoopleBriefing.make(inputs(20))
        XCTAssertEqual(try XCTUnwrap(primed.strainLowFraction), 14.0 / 21.0, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(primed.strainHighFraction), 18.0 / 21.0, accuracy: 0.001)
        XCTAssertLessThan(try XCTUnwrap(rest.strainHighFraction), try XCTUnwrap(primed.strainLowFraction))
        XCTAssertNil(WhoopleBriefing.make(inputs(nil)).strainLowFraction)
    }

    func testBriefingMentionsDebtAndHRVWhenTheyMatter() {
        let debt = WhoopleBriefing.make(inputs(50, debt: 90))
        XCTAssertTrue(debt.body.localizedCaseInsensitiveContains("sleep debt"))
        let hrv = WhoopleBriefing.make(inputs(50, hrv: -15))
        XCTAssertTrue(hrv.body.localizedCaseInsensitiveContains("HRV"))
        let quiet = WhoopleBriefing.make(inputs(50, hrv: 2, debt: 10))
        XCTAssertFalse(quiet.body.localizedCaseInsensitiveContains("sleep debt"))
    }

    // MARK: Sleep planner

    private func nights(_ minutes: [Double]) -> [(day: String, totalSleepMin: Double?)] {
        minutes.enumerated().map { (i, m) in
            (day: WhoopleDays.key("2026-11-20", offset: i), totalSleepMin: m)
        }
    }

    func testPlannerWithNoDebtUsesBaseNeedAndRoundsBedtimeToFive() {
        let plan = WhoopleSleepPlanner.plan(series: nights(Array(repeating: 480, count: 10)),
                                            baseNeedHours: 8, wakeMinutes: 7 * 60, efficiency: nil)
        XCTAssertEqual(plan.debtMin, 0, accuracy: 0.5)
        XCTAssertEqual(plan.needMin, 480, accuracy: 0.5)
        // 480 / 0.9 efficiency = 533.3 min in bed; 07:00 - 533.3 = 22:06.7 -> rounds to 22:05.
        XCTAssertEqual(plan.targetBedtimeMin, 22 * 60 + 5)
        XCTAssertEqual(plan.windDownMin, 21 * 60 + 35)
    }

    func testPlannerAddsHalfOfDebtCappedAtAnHour() {
        let short = WhoopleSleepPlanner.plan(series: nights(Array(repeating: 360, count: 10)),
                                             baseNeedHours: 8, wakeMinutes: 7 * 60, efficiency: nil)
        XCTAssertGreaterThan(short.debtMin, 60)
        XCTAssertTrue(short.isDebt)
        XCTAssertEqual(short.needMin, 480 + 60, accuracy: 0.5)      // cap hit
        let noDebt = WhoopleSleepPlanner.plan(series: nights(Array(repeating: 480, count: 10)),
                                              baseNeedHours: 8, wakeMinutes: 7 * 60, efficiency: nil)
        XCTAssertLessThan(short.targetBedtimeMin, noDebt.targetBedtimeMin)   // earlier bedtime
    }

    func testPlannerNeedsThreeNightsBeforeClaimingDebt() {
        let plan = WhoopleSleepPlanner.plan(series: nights([300, 300]), baseNeedHours: 8,
                                            wakeMinutes: 420, efficiency: nil)
        XCTAssertFalse(plan.hasEnoughData)
        XCTAssertEqual(plan.debtMin, 0)
    }

    func testPlannerClampsEfficiencyAndWrapsPastMidnight() {
        let plan = WhoopleSleepPlanner.plan(series: nights(Array(repeating: 480, count: 5)),
                                            baseNeedHours: 8, wakeMinutes: 4 * 60, efficiency: 0.5)
        // Efficiency clamps to 0.8 -> 600 min in bed; 04:00 - 10:00 wraps to 18:00.
        XCTAssertEqual(plan.timeInBedMin, 600, accuracy: 0.5)
        XCTAssertEqual(plan.targetBedtimeMin, 18 * 60)
    }

    func testClockLabelIsLocaleIndependent() {
        XCTAssertEqual(WhoopleSleepPlanner.clockLabel(minutes: 22 * 60 + 5), "10:05 PM")
        XCTAssertEqual(WhoopleSleepPlanner.clockLabel(minutes: 0), "12:00 AM")
        XCTAssertEqual(WhoopleSleepPlanner.clockLabel(minutes: 12 * 60 + 30), "12:30 PM")
        XCTAssertEqual(WhoopleSleepPlanner.clockLabel(minutes: -60), "11:00 PM")
    }

    // MARK: Streaks and records

    func testStreakCountsBackFromTodayOrYesterday() {
        let today = "2026-11-28"
        let days: Set<String> = ["2026-11-28", "2026-11-27", "2026-11-26", "2026-11-24"]
        XCTAssertEqual(WhoopleStreaks.consecutive(days, endingAt: today), 3)
        // Today not yet logged: yesterday keeps the streak alive.
        let noToday: Set<String> = ["2026-11-27", "2026-11-26"]
        XCTAssertEqual(WhoopleStreaks.consecutive(noToday, endingAt: today), 2)
        // A gap of a full day breaks it.
        let gap: Set<String> = ["2026-11-26", "2026-11-25"]
        XCTAssertEqual(WhoopleStreaks.consecutive(gap, endingAt: today), 0)
        XCTAssertEqual(WhoopleStreaks.consecutive([], endingAt: today), 0)
    }

    func testLongestRunFindsBestHistoricalStreak() {
        let days: Set<String> = ["2026-11-01", "2026-11-02", "2026-11-03", "2026-11-10", "2026-11-11"]
        XCTAssertEqual(WhoopleStreaks.longest(days), 3)
        XCTAssertEqual(WhoopleStreaks.longest([]), 0)
    }

    func testGoalDaysFilterByThreshold() {
        let values = ["2026-11-27": 9000.0, "2026-11-26": 4000.0, "2026-11-28": 8500.0]
        let hit = WhoopleStreaks.daysMeeting(values, atLeast: 8000)
        XCTAssertEqual(hit, ["2026-11-27", "2026-11-28"])
        XCTAssertEqual(WhoopleStreaks.consecutive(hit, endingAt: "2026-11-28"), 2)
    }

    func testRecordsPickRealExtremesAndSkipMissing() throws {
        let d = [
            DailyMetric(day: "2026-11-01", totalSleepMin: 400, efficiency: nil, deepMin: nil, remMin: nil,
                        lightMin: nil, disturbances: nil, restingHr: 55, avgHrv: 70, recovery: 90, strain: 40,
                        exerciseCount: nil),
            DailyMetric(day: "2026-11-02", totalSleepMin: 520, efficiency: nil, deepMin: nil, remMin: nil,
                        lightMin: nil, disturbances: nil, restingHr: 50, avgHrv: 95, recovery: 60, strain: 75,
                        exerciseCount: nil),
            DailyMetric(day: "2026-11-03", totalSleepMin: nil, efficiency: nil, deepMin: nil, remMin: nil,
                        lightMin: nil, disturbances: nil, restingHr: nil, avgHrv: nil, recovery: nil, strain: nil,
                        exerciseCount: nil),
        ]
        let r = WhoopleStreaks.records(days: d)
        XCTAssertEqual(try XCTUnwrap(r.bestRecovery).value, 90)
        XCTAssertEqual(try XCTUnwrap(r.bestRecovery).day, "2026-11-01")
        XCTAssertEqual(try XCTUnwrap(r.peakStrain).day, "2026-11-02")
        XCTAssertEqual(try XCTUnwrap(r.longestSleep).value, 520)
        XCTAssertEqual(try XCTUnwrap(r.lowestRHR).value, 50)
        XCTAssertEqual(try XCTUnwrap(r.highestHRV).value, 95)
        XCTAssertNil(WhoopleStreaks.records(days: []).bestRecovery)
    }

    func testWearDaysUseRecoveryPresence() {
        let d = [
            DailyMetric(day: "2026-11-27", totalSleepMin: nil, efficiency: nil, deepMin: nil, remMin: nil,
                        lightMin: nil, disturbances: nil, restingHr: nil, avgHrv: nil, recovery: 50, strain: nil,
                        exerciseCount: nil),
            DailyMetric(day: "2026-11-26", totalSleepMin: nil, efficiency: nil, deepMin: nil, remMin: nil,
                        lightMin: nil, disturbances: nil, restingHr: nil, avgHrv: nil, recovery: nil, strain: nil,
                        exerciseCount: nil),
        ]
        XCTAssertEqual(WhoopleStreaks.wearDays(d), ["2026-11-27"])
    }

    // MARK: Health monitor range

    func testVitalStatusAgainstPersonalBand() {
        XCTAssertEqual(WhoopleHealthRange.status(value: 60, baseline: 55, spread: 5), .inRange)
        XCTAssertEqual(WhoopleHealthRange.status(value: 30, baseline: 55, spread: 5), .low)
        XCTAssertEqual(WhoopleHealthRange.status(value: 100, baseline: 55, spread: 5), .high)
        XCTAssertEqual(WhoopleHealthRange.status(value: nil, baseline: 55, spread: 5), .noData)
        // No baseline yet -> cannot judge, never a fake "in range".
        XCTAssertEqual(WhoopleHealthRange.status(value: 60, baseline: nil, spread: nil), .noData)
    }

    func testVitalBandHasAFloorWhenSpreadIsTiny() {
        // spread 0.1 would make a 0.15 band; the 10 % floor keeps 52 inside a 50 baseline.
        XCTAssertEqual(WhoopleHealthRange.status(value: 52, baseline: 50, spread: 0.1), .inRange)
        XCTAssertEqual(WhoopleHealthRange.status(value: 58, baseline: 50, spread: 0.1), .high)
    }

    func testFixedBandsForSpo2AndSkinTemp() {
        XCTAssertEqual(WhoopleHealthRange.spo2Status(96), .inRange)
        XCTAssertEqual(WhoopleHealthRange.spo2Status(91), .low)
        XCTAssertEqual(WhoopleHealthRange.skinTempStatus(deviationC: 0.4), .inRange)
        XCTAssertEqual(WhoopleHealthRange.skinTempStatus(deviationC: 1.6), .high)
        XCTAssertEqual(WhoopleHealthRange.skinTempStatus(deviationC: -1.6), .low)
        XCTAssertEqual(WhoopleHealthRange.spo2Status(nil), .noData)
    }

    func testSummaryLabelsAreHonest() {
        let all = WhoopleHealthRange.summarize([.inRange, .inRange, .inRange, .inRange, .inRange])
        XCTAssertEqual(all.label, "WITHIN RANGE"); XCTAssertEqual(all.detail, "5/5 metrics")
        let one = WhoopleHealthRange.summarize([.inRange, .high, .inRange, .noData, .inRange])
        XCTAssertEqual(one.label, "1 OUTSIDE RANGE"); XCTAssertEqual(one.detail, "3/4 metrics in range")
        let none = WhoopleHealthRange.summarize([.noData, .noData])
        XCTAssertEqual(none.label, "NO DATA"); XCTAssertFalse(none.allInRange)
    }

    // MARK: Contributors

    func testContributorScoreAnchorsAtBaseline() {
        XCTAssertEqual(WhoopleContributors.score(value: 50, baseline: 50, higherIsBetter: true), 0.75, accuracy: 0.001)
        XCTAssertEqual(WhoopleContributors.score(value: 55, baseline: 50, higherIsBetter: true), 1.0, accuracy: 0.001)
        XCTAssertEqual(WhoopleContributors.score(value: 40, baseline: 50, higherIsBetter: true), 0.25, accuracy: 0.001)
        // Lower-is-better flips the sign (resting HR).
        XCTAssertEqual(WhoopleContributors.score(value: 45, baseline: 50, higherIsBetter: false), 1.0, accuracy: 0.001)
        XCTAssertEqual(WhoopleContributors.score(value: 0, baseline: 50, higherIsBetter: true), 0, accuracy: 0.001)
    }

    func testContributorLevels() {
        XCTAssertEqual(WhoopleContributors.level(forScore: 0.9), .optimal)
        XCTAssertEqual(WhoopleContributors.level(forScore: 0.7), .good)
        XCTAssertEqual(WhoopleContributors.level(forScore: 0.5), .fair)
        XCTAssertEqual(WhoopleContributors.level(forScore: 0.1), .attention)
        XCTAssertEqual(WhoopleContributors.level(forScore: 0.85), .optimal)
    }

    // MARK: Trend range

    func testWeekRangeComparesAgainstThePreviousWeek() throws {
        var s: [String: Double] = [:]
        for i in 0..<7 { s[WhoopleDays.key("2026-11-28", offset: -i)] = 60 }
        for i in 7..<14 { s[WhoopleDays.key("2026-11-28", offset: -i)] = 50 }
        let sum = WhoopleTrendRange.week.summarize(s, endingAt: "2026-11-28")
        XCTAssertEqual(sum.buckets.count, 7)
        XCTAssertEqual(try XCTUnwrap(sum.currentMean), 60, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(sum.previousMean), 50, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(sum.deltaPct), 20, accuracy: 0.001)
    }

    func testYearRangeBucketsIntoTwelveBlocksAndToleratesGaps() throws {
        var s: [String: Double] = [:]
        s["2026-11-28"] = 80
        s[WhoopleDays.key("2026-11-28", offset: -400)] = 40
        let sum = WhoopleTrendRange.year.summarize(s, endingAt: "2026-11-28")
        XCTAssertEqual(sum.buckets.count, 12)
        XCTAssertEqual(try XCTUnwrap(sum.buckets[11]), 80, accuracy: 0.001)
        XCTAssertNil(sum.buckets[0])                // empty block stays nil, not zero
        // 400 days back falls in the previous-year window: 80 vs 40 = +100 %.
        XCTAssertEqual(try XCTUnwrap(sum.deltaPct), 100, accuracy: 0.001)
        XCTAssertNil(WhoopleTrendRange.year.summarize(["2026-11-28": 80], endingAt: "2026-11-28").deltaPct)
    }

    func testEmptySeriesGivesNoMeans() {
        let sum = WhoopleTrendRange.month.summarize([:], endingAt: "2026-11-28")
        XCTAssertEqual(sum.buckets.count, 30)
        XCTAssertNil(sum.currentMean); XCTAssertNil(sum.deltaPct)
    }

    // MARK: Journal impact gate

    func testImpactUnlocksAtFiveYesAndFiveNo() {
        XCTAssertFalse(WhoopleImpactGate.isUnlocked(yes: 4, no: 9))
        XCTAssertFalse(WhoopleImpactGate.isUnlocked(yes: 9, no: 4))
        XCTAssertTrue(WhoopleImpactGate.isUnlocked(yes: 5, no: 5))
        XCTAssertEqual(WhoopleImpactGate.progress(yes: 2, no: 10), 0.7, accuracy: 0.001)   // (2+5)/10
        XCTAssertEqual(WhoopleImpactGate.progress(yes: 9, no: 9), 1.0, accuracy: 0.001)
    }

    func testJournalTallyCountsPerQuestion() {
        let e = [
            JournalEntry(day: "2026-11-01", question: "Alcohol", answeredYes: true, notes: nil),
            JournalEntry(day: "2026-11-02", question: "Alcohol", answeredYes: false, notes: nil),
            JournalEntry(day: "2026-11-03", question: "Alcohol", answeredYes: false, notes: nil),
            JournalEntry(day: "2026-11-03", question: "Notes", answeredYes: true, notes: "hi"),
        ]
        let t = WhoopleImpactGate.tally(e)
        XCTAssertEqual(t.first(where: { $0.question == "Alcohol" })?.yes, 1)
        XCTAssertEqual(t.first(where: { $0.question == "Alcohol" })?.no, 2)
        XCTAssertNil(t.first(where: { $0.question == "Notes" }), "free-text notes are not a behaviour")
    }

    // MARK: Setup checklist

    func testChecklistTracksRealStateAndHidesWhenDone() {
        let fresh = WhoopleSetupChecklist.items(hasDevice: false, nightsScored: 0, journalDays: 0, backupDone: false)
        XCTAssertEqual(fresh.count, 4)
        XCTAssertTrue(WhoopleSetupChecklist.shouldShow(fresh))
        XCTAssertEqual(fresh.filter(\.done).count, 0)
        let done = WhoopleSetupChecklist.items(hasDevice: true, nightsScored: 3, journalDays: 1, backupDone: true)
        XCTAssertTrue(done.allSatisfy(\.done))
        XCTAssertFalse(WhoopleSetupChecklist.shouldShow(done))
        let partial = WhoopleSetupChecklist.items(hasDevice: true, nightsScored: 2, journalDays: 0, backupDone: false)
        XCTAssertEqual(partial.filter(\.done).map(\.id), ["device"])
    }

    // MARK: Strain scale (Home ring bug: stored strain is 0-100, the old ring divided by 21)

    func testStrainFractionUsesTheStoredHundredScaleForBothDisplayScales() {
        XCTAssertEqual(WhoopleStrain.fraction(stored: 50), 0.5, accuracy: 0.0001)
        XCTAssertEqual(WhoopleStrain.fraction(stored: 100), 1.0, accuracy: 0.0001)
        XCTAssertEqual(WhoopleStrain.fraction(stored: 140), 1.0, accuracy: 0.0001)   // clamped
        XCTAssertEqual(WhoopleStrain.fraction(stored: nil), 0)
        // 21-scale target range (14-18) maps onto the same 0-1 axis as the ring.
        XCTAssertEqual(WhoopleStrain.fraction(whoopScale: 10.5), 0.5, accuracy: 0.0001)
    }

    // MARK: Stress bands

    func testStressBandAndNoDataIsNeverInvented() {
        XCTAssertEqual(WhoopleStress.band(0.4), .low)
        XCTAssertEqual(WhoopleStress.band(1.4), .medium)
        XCTAssertEqual(WhoopleStress.band(2.0), .high)
        XCTAssertEqual(WhoopleStress.band(nil), .noData)
        XCTAssertEqual(WhoopleStress.label(nil), "NO DATA")
        XCTAssertEqual(WhoopleStress.valueText(nil), "No data")
        XCTAssertEqual(WhoopleStress.valueText(1.26), "1.3")
    }

    func testStressCurrentPrefersLatestScoredHourAndFallsBackToMean() {
        let hours: [Double?] = [0.8, nil, 1.6, nil]
        XCTAssertEqual(WhoopleStress.current(hourLevels: hours, dayMean: 1.2), 1.6)
        XCTAssertEqual(WhoopleStress.current(hourLevels: [nil, nil], dayMean: 1.2), 1.2)
        XCTAssertNil(WhoopleStress.current(hourLevels: [nil], dayMean: nil))
    }

    // MARK: Erase local data

    func testEraseIdsCoverEverySourceOnceAndKeepPairingsOut() {
        let ids = WhoopleErase.dataIds(registryIds: ["strap-1", "my-whoop", "oura-1"], appleId: "apple-health")
        XCTAssertEqual(ids.filter { $0 == "my-whoop" }.count, 1)
        for must in ["strap-1", "oura-1", "my-whoop", "apple-health", "oura-api", "oura-import"] {
            XCTAssertTrue(ids.contains(must), must)
        }
        XCTAssertEqual(ids, Array(Set(ids)).sorted(), "stable, de-duplicated order")
        XCTAssertFalse(ids.contains(""))
    }

    func testEraseConfirmationNamesWhatIsKept() {
        XCTAssertTrue(WhoopleErase.confirmationMessage.contains("cannot be undone"))
        XCTAssertTrue(WhoopleErase.confirmationMessage.localizedCaseInsensitiveContains("paired devices"))
    }

    func testPlannerHonoursSmartAlarmLeadAndNormalisesEfficiency() {
        let plan = WhoopleSleepPlanner.plan(series: nights(Array(repeating: 480, count: 5)),
                                            baseNeedHours: 8, wakeMinutes: 7 * 60, efficiency: nil,
                                            windDownLeadMin: 45)
        XCTAssertEqual(plan.windDownMin, plan.targetBedtimeMin - 45)
        XCTAssertEqual(WhoopleSleepPlanner.normalizedEfficiency([92, 88, nil]) ?? 0, 0.90, accuracy: 0.001)
        XCTAssertEqual(WhoopleSleepPlanner.normalizedEfficiency([0.9, 0.9]) ?? 0, 0.9, accuracy: 0.001)
        XCTAssertNil(WhoopleSleepPlanner.normalizedEfficiency([nil]))
    }
}
