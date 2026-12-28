import Foundation
import StrandAnalytics

/// Sleep planner: tonight's need (base need + a share of accumulated debt), the bedtime that hits it
/// for a given wake time, and a wind-down time. Feeds the Smart Alarm card and the Sleep screen.
struct WhoopleSleepPlan: Equatable {
    var debtMin: Double
    var needMin: Double
    var timeInBedMin: Double
    /// Minutes from midnight, rounded to 5.
    var targetBedtimeMin: Int
    var windDownMin: Int
    var hasEnoughData: Bool
    var isDebt: Bool { debtMin >= SleepDebt.minimumDebtMin }
}

enum WhoopleSleepPlanner {
    static let minNightsForDebt = 3
    static let maxPayback: Double = 60          // never ask for more than +1 h in one night
    static let paybackShare: Double = 0.5       // repay half the debt tonight, the rest over the next night
    static let defaultEfficiency = 0.9
    static let defaultWindDownLeadMin = 30

    /// Stored efficiency may be a 0–1 fraction or a 0–100 percent depending on the source; normalise to 0–1.
    static func normalizedEfficiency(_ values: [Double?]) -> Double? {
        let xs = values.compactMap { $0 }.filter { $0 > 0 }.map { $0 > 1.5 ? $0 / 100 : $0 }
        return xs.isEmpty ? nil : xs.reduce(0, +) / Double(xs.count)
    }

    static func plan(series: [(day: String, totalSleepMin: Double?)], baseNeedHours: Double,
                     wakeMinutes: Int, efficiency: Double?,
                     windDownLeadMin: Int = defaultWindDownLeadMin) -> WhoopleSleepPlan {
        let usable = series.filter { ($0.totalSleepMin ?? 0) > 0 }.count
        let enough = usable >= minNightsForDebt
        let debt = enough ? SleepDebt.ledger(series: series, needHours: baseNeedHours).magnitudeMin : 0
        let base = max(baseNeedHours, 0) * 60
        let extra = min(debt * paybackShare, maxPayback)
        let need = base + (debt >= SleepDebt.minimumDebtMin ? extra : 0)
        let eff = min(max(efficiency ?? defaultEfficiency, 0.8), 0.95)
        let inBed = need / eff
        let raw = Double(wakeMinutes) - inBed
        let bed = Int((raw / 5).rounded()) * 5
        let wrapped = ((bed % 1440) + 1440) % 1440
        return .init(debtMin: debt, needMin: need, timeInBedMin: inBed, targetBedtimeMin: wrapped,
                     windDownMin: ((wrapped - windDownLeadMin) % 1440 + 1440) % 1440, hasEnoughData: enough)
    }

    /// "10:05 PM" — fixed format so it never depends on the device locale/region.
    static func clockLabel(minutes: Int) -> String {
        let m = ((minutes % 1440) + 1440) % 1440
        let h24 = m / 60, mm = m % 60
        let h12 = h24 % 12 == 0 ? 12 : h24 % 12
        return String(format: "%d:%02d %@", h12, mm, h24 < 12 ? "AM" : "PM")
    }

    static func durationLabel(minutes: Double) -> String {
        let t = Int(minutes.rounded())
        return t >= 60 ? (t % 60 == 0 ? "\(t / 60)h" : "\(t / 60)h \(t % 60)m") : "\(t)m"
    }
}
