import Foundation

/// What the Live HR banner (Lock Screen / Dynamic Island) shows besides the heart rate, resolved so it reads the
/// SAME values the app shows. Pure so `StrandTests` covers it.
///
/// Why this exists: the banner's "Charge" is the day's recovery SCORE, not the strap's battery, and it sat next to
/// a heart rate on a banner that said nothing about the battery, so a low Charge score read as "the strap is at
/// 12%" while the app (correctly) showed the battery at 100%. Effort was the raw 0-100 integer while the app
/// shows it on the user's chosen scale (0-21 by default on Whoople), so the two could never match.
enum LiveHRBannerStats {
    /// The active device's battery, rounded, through the one seam every readout uses (`LiveConsoleReadout`).
    static func battery(activeIsWhoop: Bool, whoopPct: Double?, ringPct: Int?) -> Int? {
        LiveConsoleReadout.batteryPercent(activeIsWhoop: activeIsWhoop, whoopPct: whoopPct, ringPct: ringPct)
    }

    /// Effort for the banner, formatted exactly like the app's `UnitFormatter.effortDisplay`.
    static func effortLabel(strain: Double?, scale: EffortScale) -> String? {
        strain.map { UnitFormatter.effortDisplay($0, scale: scale) }
    }
}
