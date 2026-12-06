import Foundation
import WhoopStore

/// Honest streaks and personal records, computed only from days that actually exist in the store.
enum WhoopleStreaks {
    /// Consecutive days ending today — or yesterday if today isn't logged yet, so an unfinished day
    /// doesn't read as a broken streak.
    static func consecutive(_ days: Set<String>, endingAt today: String) -> Int {
        var cursor = days.contains(today) ? today : WhoopleDays.key(today, offset: -1)
        var n = 0
        while days.contains(cursor) {
            n += 1
            cursor = WhoopleDays.key(cursor, offset: -1)
        }
        return n
    }

    static func longest(_ days: Set<String>) -> Int {
        var best = 0
        for d in days where !days.contains(WhoopleDays.key(d, offset: -1)) {
            var n = 0, c = d
            while days.contains(c) { n += 1; c = WhoopleDays.key(c, offset: 1) }
            best = max(best, n)
        }
        return best
    }

    static func daysMeeting(_ values: [String: Double], atLeast threshold: Double) -> Set<String> {
        Set(values.filter { $0.value >= threshold }.keys)
    }

    /// Days the device produced a recovery score (i.e. it was worn overnight).
    static func wearDays(_ days: [DailyMetric]) -> Set<String> {
        Set(days.filter { $0.recovery != nil }.map(\.day))
    }

    struct Record: Equatable { let day: String; let value: Double }
    struct Records: Equatable {
        var bestRecovery: Record?
        var peakStrain: Record?
        var longestSleep: Record?
        var lowestRHR: Record?
        var highestHRV: Record?
    }

    static func records(days: [DailyMetric]) -> Records {
        func best(_ f: (DailyMetric) -> Double?, max isMax: Bool = true) -> Record? {
            let c = days.compactMap { d in f(d).map { Record(day: d.day, value: $0) } }
            return isMax ? c.max { $0.value < $1.value } : c.min { $0.value < $1.value }
        }
        return Records(bestRecovery: best { $0.recovery },
                       peakStrain: best { $0.strain },
                       longestSleep: best { $0.totalSleepMin },
                       lowestRHR: best({ $0.restingHr.map(Double.init) }, max: false),
                       highestHRV: best { $0.avgHrv })
    }
}
