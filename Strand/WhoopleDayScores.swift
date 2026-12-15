import Foundation
import StrandAnalytics
import WhoopStore

/// Single resolver for Whoople Sleep / Recovery / Strain rings and detail heroes.
public enum WhoopleDayScores {
    public struct DemoRingValues: Equatable, Sendable {
        public let sleepPct: Double
        public let recoveryPct: Double
        public let strain: Double

        public init(sleepPct: Double, recoveryPct: Double, strain: Double) {
            self.sleepPct = sleepPct
            self.recoveryPct = recoveryPct
            self.strain = strain
        }
    }

    public struct Snapshot: Equatable, Sendable {
        public let todayRow: DailyMetric?
        public let sleepDay: DailyMetric?
        public let recoveryDay: DailyMetric?
        public let sleepPerf: Double?
        public let recovery: Double?
        public let strain: Double?
        public let steps: Int?
        public let sleepCarriedForward: Bool
        public let recoveryCarriedForward: Bool

        public var sleepContextCaps: String {
            sleepCarriedForward ? "LAST NIGHT" : "TODAY"
        }

        public var recoveryContextCaps: String {
            recoveryCarriedForward ? "LAST NIGHT" : "TODAY"
        }

        public var strainContextCaps: String { "TODAY" }
    }

    /// Freshest strictly-prior day with banked sleep minutes. `days` is oldest→newest.
    public nonisolated static func lastBankedSleepDay(days: [DailyMetric], todayKey: String) -> DailyMetric? {
        days.last(where: { ($0.totalSleepMin ?? 0) > 0 && $0.day < todayKey })
    }

    /// Rest composite for display: prefers the persisted `sleep_performance` point, else the on-row
    /// composite, else a neutral estimate when only total sleep minutes are banked (no efficiency yet).
    public nonisolated static func sleepPerformance(
        for row: DailyMetric,
        seriesValue: Double? = nil
    ) -> Double? {
        if let seriesValue { return seriesValue }
        if let composite = AnalyticsEngine.Rest.composite(daily: row) { return composite }
        guard let tstMin = row.totalSleepMin, tstMin > 0 else { return nil }
        let eff = row.efficiency ?? 0.88
        let tstSec = tstMin * 60
        let deepMin = row.deepMin ?? tstMin * 0.18
        let remMin = row.remMin ?? tstMin * 0.22
        return AnalyticsEngine.Rest.composite(
            tstSeconds: tstSec,
            inBedSeconds: tstSec / max(eff, 0.01),
            efficiency: eff,
            restorativeSeconds: (deepMin + remMin) * 60,
            needHours: AnalyticsEngine.Rest.defaultNeedHours,
            consistency: nil,
            deepSeconds: deepMin * 60
        )
    }

    public nonisolated static func resolve(
        days: [DailyMetric],
        today: DailyMetric?,
        todayKey: String,
        demo: DemoRingValues?,
        sleepPerformanceByDay: [String: Double] = [:]
    ) -> Snapshot {
        let todayRow = today ?? days.first(where: { $0.day == todayKey })

        if let demo {
            return Snapshot(
                todayRow: todayRow,
                sleepDay: todayRow,
                recoveryDay: todayRow,
                sleepPerf: demo.sleepPct,
                recovery: demo.recoveryPct,
                strain: demo.strain,
                steps: todayRow?.steps,
                sleepCarriedForward: false,
                recoveryCarriedForward: false
            )
        }

        var sleepDay = todayRow
        var sleepCarried = false
        var sleepPerf: Double?
        if let row = todayRow, (row.totalSleepMin ?? 0) > 0 {
            sleepDay = row
            sleepCarried = false
            sleepPerf = sleepPerformance(for: row, seriesValue: sleepPerformanceByDay[row.day])
        } else if let todayScore = sleepPerformanceByDay[todayKey] {
            sleepDay = todayRow
            sleepCarried = false
            sleepPerf = todayScore
        } else if let banked = lastBankedSleepDay(days: days, todayKey: todayKey) {
            sleepDay = banked
            sleepCarried = true
            sleepPerf = sleepPerformance(for: banked, seriesValue: sleepPerformanceByDay[banked.day])
        }

        var recoveryDay = todayRow
        var recoveryCarried = false
        var recovery = todayRow?.recovery
        if recovery == nil, let vitals = DailyMetric.lastVitalsDay(days: days, todayKey: todayKey),
           vitals.recovery != nil {
            recoveryDay = vitals
            recoveryCarried = true
            recovery = vitals.recovery
        }

        return Snapshot(
            todayRow: todayRow,
            sleepDay: sleepDay,
            recoveryDay: recoveryDay,
            sleepPerf: sleepPerf,
            recovery: recovery,
            strain: todayRow?.strain,
            steps: todayRow?.steps,
            sleepCarriedForward: sleepCarried,
            recoveryCarriedForward: recoveryCarried
        )
    }
}