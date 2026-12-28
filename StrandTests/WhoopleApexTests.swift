import XCTest
import WhoopStore
@testable import Strand

final class WhoopleApexTests: XCTestCase {
    func testDotMatrixContainsRequiredGlyphs() {
        for ch in Array("0123456789hgof%/-. ") {
            XCTAssertNotNil(WhoopleDotMatrix.glyphs[ch], "missing glyph \(ch)")
            XCTAssertEqual(WhoopleDotMatrix.glyphs[ch]?.count, 7)
        }
    }

    func testDotMatrixLayoutLightsDigits() {
        let layout = WhoopleDotMatrix.layout("6h42", dot: 4, gap: 2, charGap: 8)
        XCTAssertFalse(layout.dots.isEmpty)
        XCTAssertGreaterThan(layout.width, 20.0)
        XCTAssertEqual(layout.height, 40.0, accuracy: 0.01)
    }

    func testDurationAndPercentGlyphs() {
        XCTAssertEqual(WhoopleDotMatrix.durationGlyph(402), "6h42")
        XCTAssertEqual(WhoopleDotMatrix.percentGlyph(84), "84%")
        XCTAssertEqual(WhoopleDotMatrix.gramsGlyph(14), "14g")
        XCTAssertEqual(WhoopleDotMatrix.durationGlyph(nil), "--")
    }

    func testEveningHoursAreSixPmThroughFiveFiftyNine() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        func date(hour: Int) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: hour))!
        }
        XCTAssertFalse(WhoopleApexAppearance.isEveningHour(date(hour: 6), calendar: calendar))
        XCTAssertFalse(WhoopleApexAppearance.isEveningHour(date(hour: 17), calendar: calendar))
        XCTAssertTrue(WhoopleApexAppearance.isEveningHour(date(hour: 18), calendar: calendar))
        XCTAssertTrue(WhoopleApexAppearance.isEveningHour(date(hour: 23), calendar: calendar))
        XCTAssertTrue(WhoopleApexAppearance.isEveningHour(date(hour: 0), calendar: calendar))
        XCTAssertTrue(WhoopleApexAppearance.isEveningHour(date(hour: 5), calendar: calendar))
    }

    func testAppearanceOverrideBeatsTheClock() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let evening = calendar.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: 21))!
        XCTAssertTrue(WhoopleApexAppearance.isDark(preference: .auto, now: evening, calendar: calendar))
        XCTAssertFalse(WhoopleApexAppearance.isDark(preference: .light, now: evening, calendar: calendar))
        XCTAssertTrue(WhoopleApexAppearance.isDark(preference: .dark, now: evening, calendar: calendar))
    }

    func testLaunchArgumentParsesAppearance() {
        XCTAssertEqual(
            WhoopleApexAppearance.preference(fromLaunchArguments: ["app", "-WhoopleRestyleAppearance", "dark"]),
            .dark
        )
        XCTAssertEqual(
            WhoopleApexAppearance.preference(fromLaunchArguments: ["app", "-WhoopleRestyleAppearance", "auto"]),
            .auto
        )
        XCTAssertEqual(
            WhoopleApexAppearance.preference(fromLaunchArguments: ["app", "-WhoopleRestyleAppearance", "system"]),
            .auto
        )
    }

    func testFoodBadgesAlwaysShowCarbsAndSugar() {
        XCTAssertEqual(WhoopleFoodFormat.carbsBadge(12), "12g carbs")
        XCTAssertEqual(WhoopleFoodFormat.sugarBadge(2), "2g sugar")
        XCTAssertEqual(WhoopleFoodFormat.carbsBadge(0), "0g carbs")
        XCTAssertEqual(WhoopleFoodFormat.sugarBadge(0), "0g sugar")
        XCTAssertTrue(WhoopleFoodFormat.underSugarLimit(consumed: 14))
        XCTAssertFalse(WhoopleFoodFormat.underSugarLimit(consumed: 26))
        XCTAssertEqual(WhoopleFoodFormat.sugarLeft(consumed: 14), 11.0)
    }

    func testTwentyQuestionsDemoMatchesMockup() {
        let demo = WhoopleTwentyQuestions.demo
        XCTAssertEqual(demo.sleepMin, 402.0)
        XCTAssertEqual(demo.recovery, 84.0)
        XCTAssertEqual(demo.hrv, 48.0)
        XCTAssertEqual(demo.sugarG, 14.0)
        XCTAssertEqual(demo.carbsG, 68.0)
        XCTAssertEqual(WhoopleTwentyQuestions.bedtimeCostGlyph(sleepMin: demo.sleepMin), "-1h48")
        XCTAssertEqual(WhoopleTwentyQuestions.triggers(demo).stacked, 1)
        XCTAssertEqual(WhoopleTwentyQuestions.deviceAgreement(demo).agreeCount, 3)
        XCTAssertEqual(WhoopleTwentyQuestions.stepsRemaining(steps: demo.steps), 3860)
        XCTAssertTrue(WhoopleTwentyQuestions.fastingUnder110(104))
        XCTAssertFalse(WhoopleTwentyQuestions.fastingUnder110(110))
    }

    func testDayScoresStayTheSharedSource() {
        let today = DailyMetric(
            day: "2026-12-28",
            totalSleepMin: 402,
            efficiency: nil,
            deepMin: 72,
            remMin: nil,
            lightMin: nil,
            disturbances: nil,
            restingHr: nil,
            avgHrv: 48,
            recovery: 84,
            strain: 9.4,
            exerciseCount: nil
        )
        let snap = WhoopleDayScores.resolve(
            days: [today],
            today: today,
            todayKey: "2026-12-28",
            demo: nil
        )
        XCTAssertEqual(snap.recovery, 84.0)
        XCTAssertEqual(snap.strain, 9.4)
        XCTAssertEqual(snap.sleepDay?.totalSleepMin, 402.0)
    }
}
