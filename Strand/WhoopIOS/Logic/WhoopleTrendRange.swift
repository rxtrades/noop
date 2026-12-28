import Foundation

/// Week / Month / Year trend windows with a "vs previous period" comparison.
enum WhoopleTrendRange: String, CaseIterable, Identifiable {
    case week = "Week", month = "Month", year = "Year"
    var id: String { rawValue }

    var days: Int { switch self { case .week: 7; case .month: 30; case .year: 360 } }
    /// Days per plotted bucket (year is 12 × 30-day blocks).
    var bucketDays: Int { self == .year ? 30 : 1 }
    var previousLabel: String { switch self { case .week: "vs prev 7 days"; case .month: "vs prev 30 days"; case .year: "vs prev year" } }

    struct Summary: Equatable {
        /// Oldest → newest; nil where the bucket has no data (never zero-filled).
        var buckets: [Double?]
        var currentMean: Double?
        var previousMean: Double?
        var deltaPct: Double?
    }

    func summarize(_ series: [String: Double], endingAt today: String) -> Summary {
        func window(endOffset: Int) -> [Double?] {
            let n = days / bucketDays
            return (0..<n).map { b -> Double? in
                let newestOffset = endOffset - (n - 1 - b) * bucketDays
                let vals = (0..<bucketDays).compactMap { i in
                    series[WhoopleDays.key(today, offset: newestOffset - i)]
                }
                return vals.isEmpty ? nil : vals.reduce(0, +) / Double(vals.count)
            }
        }
        func mean(endOffset: Int) -> Double? {
            let vals = (0..<days).compactMap { series[WhoopleDays.key(today, offset: endOffset - $0)] }
            return vals.isEmpty ? nil : vals.reduce(0, +) / Double(vals.count)
        }
        let cur = mean(endOffset: 0), prev = mean(endOffset: -days)
        var delta: Double?
        if let cur, let prev, prev != 0 { delta = (cur - prev) / abs(prev) * 100 }
        return Summary(buckets: window(endOffset: 0), currentMean: cur, previousMean: prev, deltaPct: delta)
    }
}
