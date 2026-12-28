import XCTest
@testable import Strand

/// The Home bell badge and the notifications list are one function. These pin that the count is the
/// number of unread rows, including the demo conditions (seated 52, threshold 45, journal on).
final class WhoopleNotificationFeedTests: XCTestCase {

    func testBadgeAlwaysEqualsUnreadItems() {
        let seated = [0, 44, 45, 52, 90]
        let thresholds = [45, 60]
        let flags = [false, true]
        let readSets: [Set<WhoopleNotificationFeed.Kind>] = [
            [],
            [.journal],
            [.moveBreak, .wakeBackup],
            Set(WhoopleNotificationFeed.Kind.allCases)
        ]
        for minutes in seated {
            for threshold in thresholds {
                for journal in flags {
                    for alarm in flags {
                        for read in readSets {
                            let inputs = WhoopleNotificationFeed.Inputs(
                                seatedMinutes: minutes,
                                thresholdMinutes: threshold,
                                journalReminderOn: journal,
                                smartAlarmOn: alarm,
                                readKinds: read
                            )
                            let unread = WhoopleNotificationFeed.unreadItems(from: inputs)
                            XCTAssertEqual(
                                WhoopleNotificationFeed.badgeCount(from: inputs),
                                unread.count,
                                "badge drifted from unread rows for seated \(minutes) threshold \(threshold)"
                            )
                            XCTAssertTrue(unread.allSatisfy { !read.contains($0.kind) })
                            XCTAssertEqual(
                                unread.map(\.kind),
                                WhoopleNotificationFeed.items(from: inputs).filter { !$0.read }.map(\.kind)
                            )
                        }
                    }
                }
            }
        }
    }

    /// Demo harness: seated 52 min, 45 min threshold, journal reminder on, wake backup off.
    func testDemoConditionsShowTwoUnreadItemsMatchingTheBadge() {
        let inputs = WhoopleNotificationFeed.Inputs(
            seatedMinutes: 52,
            thresholdMinutes: 45,
            journalReminderOn: true,
            smartAlarmOn: false,
            readKinds: []
        )
        let unread = WhoopleNotificationFeed.unreadItems(from: inputs)
        XCTAssertEqual(WhoopleNotificationFeed.badgeCount(from: inputs), 2)
        XCTAssertEqual(unread.count, 2)
        XCTAssertEqual(unread.map(\.kind), [.moveBreak, .journal])
        XCTAssertEqual(unread.map(\.title), ["Move break", "Journal"])
        XCTAssertTrue(unread[0].body.contains("52"))
    }

    func testReadingAKindDropsItFromTheBadgeAndTheListUntilTheNextDay() {
        let suite = "WhoopleNotificationFeedTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let today = "2026-12-17"
        WhoopleNotificationReads.markRead([.journal], on: today, defaults: defaults)

        let read = WhoopleNotificationReads.readKinds(on: today, defaults: defaults)
        let inputs = WhoopleNotificationFeed.Inputs(
            seatedMinutes: 52,
            thresholdMinutes: 45,
            journalReminderOn: true,
            smartAlarmOn: true,
            readKinds: read
        )
        let unread = WhoopleNotificationFeed.unreadItems(from: inputs)
        XCTAssertEqual(WhoopleNotificationFeed.badgeCount(from: inputs), unread.count)
        XCTAssertEqual(unread.map(\.kind), [.moveBreak, .wakeBackup])
        XCTAssertTrue(WhoopleNotificationReads.readKinds(on: "2026-12-18", defaults: defaults).isEmpty)

        WhoopleNotificationReads.clear(defaults: defaults)
        XCTAssertTrue(WhoopleNotificationReads.readKinds(on: today, defaults: defaults).isEmpty)
    }

    func testLocalDayKeyUsesTheGivenCalendar() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 17))!
        XCTAssertEqual(WhoopleNotificationReads.localDayKey(date, calendar: calendar), "2026-12-17")
    }
}
