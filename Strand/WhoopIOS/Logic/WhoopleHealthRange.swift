import Foundation

/// Health Monitor: is each overnight vital inside the wearer's own normal band? Never claims
/// "in range" without a personal baseline to compare against.
enum WhoopleHealthRange {
    enum Status: Equatable { case inRange, low, high, noData }

    static func status(value: Double?, baseline: Double?, spread: Double?) -> Status {
        guard let value, let baseline, baseline > 0 else { return .noData }
        let band = max(1.5 * (spread ?? 0), 0.1 * baseline)
        if value > baseline + band { return .high }
        if value < baseline - band { return .low }
        return .inRange
    }

    /// Resting SpO₂ below ~92 % is outside a normal range for a healthy sleeper.
    static func spo2Status(_ pct: Double?) -> Status {
        guard let pct else { return .noData }
        return pct < 92 ? .low : .inRange
    }

    static func skinTempStatus(deviationC: Double?) -> Status {
        guard let d = deviationC else { return .noData }
        if d > 1.0 { return .high }
        if d < -1.0 { return .low }
        return .inRange
    }

    struct Summary: Equatable { let label: String; let detail: String; let allInRange: Bool }

    static func summarize(_ statuses: [Status]) -> Summary {
        let known = statuses.filter { $0 != .noData }
        guard !known.isEmpty else { return .init(label: "NO DATA", detail: "Wear overnight to see ranges", allInRange: false) }
        let inRange = known.filter { $0 == .inRange }.count
        if inRange == known.count {
            return .init(label: "WITHIN RANGE", detail: "\(inRange)/\(known.count) metrics", allInRange: true)
        }
        return .init(label: "\(known.count - inRange) OUTSIDE RANGE",
                     detail: "\(inRange)/\(known.count) metrics in range", allInRange: false)
    }
}
