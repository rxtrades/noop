import Foundation

/// Contributors to a score (Recovery / Sleep): how each input compares with the wearer's own baseline.
enum WhoopleContributors {
    enum Level: Equatable { case optimal, good, fair, attention }

    /// 0…1. The baseline scores 0.75; ±10 % moves the score by ±0.25 up to the 0/1 clamps.
    static func score(value: Double, baseline: Double, higherIsBetter: Bool) -> Double {
        guard baseline > 0 else { return 0.5 }
        var rel = (value - baseline) / baseline          // +0.1 = 10 % above
        if !higherIsBetter { rel = -rel }
        return min(max(0.75 + rel * 2.5, 0), 1)
    }

    static func level(forScore s: Double) -> Level {
        if s >= 0.85 { return .optimal }
        if s >= 0.65 { return .good }
        if s >= 0.4 { return .fair }
        return .attention
    }
}
