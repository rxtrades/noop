import Foundation

/// Rule-based "daily briefing" for Home. No LLM, no network: a verdict from Recovery, a strain target
/// range, and one sentence of plain-English context drawn only from numbers the user actually has.
struct WhoopleBriefing: Equatable {
    enum Verdict: Equatable { case primed, moderate, rest, building }

    struct Inputs: Equatable {
        var recovery: Double?
        /// Last night's HRV as % above/below the personal baseline (negative = below).
        var hrvPctVsBaseline: Double?
        var sleepPerformance: Double?
        /// Positive minutes of accumulated sleep debt.
        var sleepDebtMin: Double?
    }

    let verdict: Verdict
    let headline: String
    let body: String
    /// Suggested strain window as fractions of the 0–21 gauge, nil while the baseline is building.
    let strainLowFraction: Double?
    let strainHighFraction: Double?

    static func make(_ i: Inputs) -> WhoopleBriefing {
        guard let r = i.recovery else {
            return .init(verdict: .building, headline: "Building your baseline",
                         body: "Wear your device overnight and a recovery score, a strain target and today's plan will show up here.",
                         strainLowFraction: nil, strainHighFraction: nil)
        }
        let verdict: Verdict = r >= 67 ? .primed : (r >= 34 ? .moderate : .rest)
        let (headline, lo, hi): (String, Double, Double) = {
            switch verdict {
            case .primed:   return ("Primed to push", 14, 18)
            case .moderate: return ("Steady day", 10, 14)
            case .rest:     return ("Prioritize recovery", 0, 10)
            case .building: return ("", 0, 0)
            }
        }()
        var parts: [String] = []
        switch verdict {
        case .primed:   parts.append("Recovery is \(Int(r.rounded()))%, so your body can take a hard session.")
        case .moderate: parts.append("Recovery is \(Int(r.rounded()))%. Train, but keep it controlled.")
        case .rest:     parts.append("Recovery is only \(Int(r.rounded()))%. Keep effort light and protect tonight's sleep.")
        case .building: break
        }
        if let h = i.hrvPctVsBaseline, h <= -10 {
            parts.append("HRV is \(Int(abs(h).rounded()))% below your baseline.")
        } else if let h = i.hrvPctVsBaseline, h >= 10 {
            parts.append("HRV is \(Int(h.rounded()))% above your baseline.")
        }
        if let d = i.sleepDebtMin, d >= 60 {
            let h = Int(d) / 60, m = Int(d) % 60
            parts.append("You're carrying \(h > 0 ? "\(h)h " : "")\(m)m of sleep debt; an earlier night helps.")
        } else if let s = i.sleepPerformance, s < 70 {
            parts.append("Sleep performance was \(Int(s.rounded()))% of what you needed.")
        }
        return .init(verdict: verdict, headline: headline, body: parts.joined(separator: " "),
                     strainLowFraction: lo / 21.0, strainHighFraction: hi / 21.0)
    }
}
