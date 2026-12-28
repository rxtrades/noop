import Foundation

/// Stored Effort/strain is on a 0–100 axis regardless of the display scale (`UnitFormatter.effortDisplay`
/// rescales to 0–21 only for text). Rings and charts must therefore divide by 100 — Home used to divide
/// by 21 on the WHOOP scale, which pinned the ring at 100 % for any stored value above 21.
enum WhoopleStrain {
    static func fraction(stored: Double?) -> Double { min(max((stored ?? 0) / 100, 0), 1) }
    static func fraction(whoopScale v: Double) -> Double { min(max(v / 21, 0), 1) }
}

/// Stress presentation rules. One formula only (the real daytime-stress engine); with no signal the UI
/// shows "No data", never a made-up number.
enum WhoopleStress {
    static let missingValueText = "No data"
    enum Band: Equatable { case low, medium, high, noData }

    static func band(_ level: Double?) -> Band {
        guard let level else { return .noData }
        if level < 1.0 { return .low }
        if level < 2.0 { return .medium }
        return .high
    }

    static func label(_ level: Double?) -> String {
        switch band(level) {
        case .low: return "LOW"
        case .medium: return "MEDIUM"
        case .high: return "HIGH"
        case .noData: return missingValueText.uppercased()
        }
    }

    static func valueText(_ level: Double?) -> String {
        level.map { String(format: "%.1f", $0) } ?? missingValueText
    }

    /// Latest scored hour, else the day mean, else nil.
    static func current(hourLevels: [Double?], dayMean: Double?) -> Double? {
        hourLevels.reversed().compactMap { $0 }.first ?? dayMean
    }
}
