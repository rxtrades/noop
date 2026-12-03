import Foundation

// HydrationGoal.swift — pure daily hydration goal math for the opt-in Hydration tracker (MVP).
//
// LOCAL-ONLY, OPT-IN, MANUAL-FIRST: the user logs water with quick taps; this enum computes the day's
// target in ml. It is a plain, transparent guide built from a sex baseline plus a small bump scaled by
// the day's Effort (strain) — NEVER medical advice and never an invented measurement. The whole formula
// lives here so it is headless and unit-tested, and is BYTE-IDENTICAL to the Android twin
// (com.noop.analytics.HydrationGoal): same Int constants, same round-then-clamp, same integer rounding.
// Do not change a constant or a rule on one platform without the other.
//
//   GOAL(ml) = roundToNearest( sexBaseline + effortBump, 50 )
//     sexBaseline : male 3700, female 2700, unspecified/other 3200 ml
//     effortBump  : clamp(round(effort/100 · 700), 0…700); 0 when no Effort is available
//
// `effort` is the day's Effort/strain score on NOOP's native 0…100 scale (the value stored as
// `DailyMetric.strain`). The bump is intentionally modest (≤ 0.7 L) so a hard day nudges the target up
// without ever turning the guide into a hard rule.
public enum HydrationGoal {

    // MARK: - Constants (mirror these EXACTLY in the Android twin — they are Int there)

    /// Baseline target by sex, in millilitres, before the Effort bump.
    public static let baselineMaleML = 3700
    public static let baselineFemaleML = 2700
    /// Used for "unspecified" / "other" / any unrecognised sex token.
    public static let baselineOtherML = 3200

    /// The most the Effort bump can add (ml) — reached at Effort 100.
    public static let maxEffortBumpML = 700

    /// The goal is rounded to the nearest multiple of this (ml) for a clean read-out.
    public static let roundToML = 50

    // MARK: - Quick-log amounts (ml) — the three tap sizes

    public static let sipML = 30
    public static let cupML = 237     // a US cup (8 fl oz)
    public static let bottleML = 500  // a standard small water bottle

    // MARK: - Pieces (each pure + independently testable; mirror the Kotlin twin)

    /// Baseline ml for a sex token. Case- and whitespace-insensitive; "male"/"m" and "female"/"f" map to
    /// their baselines, anything else ("nonbinary", "other", "", unknown) maps to the unspecified baseline
    /// — we never guess a sex we weren't given.
    public static func baselineForSex(_ sex: String) -> Int {
        switch sex.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "male", "m":   return baselineMaleML
        case "female", "f": return baselineFemaleML
        default:            return baselineOtherML
        }
    }

    /// The Effort bump (ml) for a day's Effort score on the 0…100 scale: `round(effort/100 · 700)` then
    /// clamped to 0…700. `effort == nil` (no Effort yet today) yields 0 — never a fabricated bump. Rounds
    /// FIRST then clamps the OUTPUT (matching the Kotlin twin), so an out-of-range input can't blow past
    /// the cap. A non-finite effort is treated as "no Effort" (0).
    public static func effortBump(effort: Double?) -> Int {
        guard let effort, effort.isFinite else { return 0 }
        let raw = Int((effort / 100.0 * Double(maxEffortBumpML)).rounded())
        return min(maxEffortBumpML, max(0, raw))
    }

    /// Round `value` to the nearest multiple of `step` (step > 0). Half rounds up — `((value + step/2) /
    /// step) * step` on non-negative ints — matching the Kotlin twin and Swift's away-from-zero rounding.
    public static func roundToNearest(_ value: Int, step: Int) -> Int {
        guard step > 0 else { return value }
        return ((value + step / 2) / step) * step
    }

    // MARK: - The goal

    /// The day's hydration goal in ml: `roundToNearest(sexBaseline + effortBump, 50)`. Pure — feed it the
    /// profile sex token and the day's Effort score (or nil). The result is always a multiple of 50.
    public static func dailyGoalML(sex: String, effort: Double?) -> Int {
        roundToNearest(baselineForSex(sex) + effortBump(effort: effort), step: roundToML)
    }

    // MARK: - Volume display (metric litres / ml, imperial US fl oz)

    /// Display unit for water. Storage is always millilitres; this only changes how amounts are shown
    /// and how a typed/stepped amount is converted back to ml on save. Matches the app's UnitSystem
    /// raw values so a caller can pass `HydrationVolumeSystem(rawValue: unitSystem.rawValue)`.
    public enum VolumeSystem: String, Equatable, Sendable {
        case metric
        case imperial
    }

    /// 1 US fluid ounce in millilitres (exactly 29.5735295625). The conversion factor every water
    /// surface uses; do not invent a rounded stand-in at a call site.
    public static let millilitresPerUSFluidOunce = 29.5735295625

    /// Imperial quick-add sizes in fl oz (8 / 12 / 16 / 20). Converted to ml on log.
    public static let imperialQuickAddFlOz: [Int] = [8, 12, 16, 20]

    /// A quick-log chip: the button title and the millilitres written to the store.
    public struct QuickAmount: Equatable, Sendable {
        public let title: String
        public let ml: Int
        public init(title: String, ml: Int) { self.title = title; self.ml = ml }
    }

    /// Litres (ml / 1000) for the litre read-outs.
    public static func litres(fromML ml: Double) -> Double { ml / 1000.0 }

    /// US fluid ounces from a stored millilitre amount.
    public static func fluidOunces(fromML ml: Double) -> Double { ml / millilitresPerUSFluidOunce }

    /// Millilitres from a user-entered US fluid-ounce amount. Rounds to the nearest whole ml so the
    /// stored value stays an Int like every other log.
    public static func millilitres(fromFluidOunces oz: Double) -> Int {
        Int((oz * millilitresPerUSFluidOunce).rounded())
    }

    /// Convert a display-unit amount back to stored ml. Metric display is already ml; imperial is fl oz.
    public static func millilitres(fromDisplay value: Double, system: VolumeSystem) -> Int {
        switch system {
        case .metric:   return Int(value.rounded())
        case .imperial: return millilitres(fromFluidOunces: value)
        }
    }

    /// The display-unit magnitude of a stored ml amount (litres stay on the total/goal path; this is
    /// the unit the amount sheet and a single drink use: ml or fl oz).
    public static func displayValue(fromML ml: Double, system: VolumeSystem) -> Double {
        switch system {
        case .metric:   return ml
        case .imperial: return fluidOunces(fromML: ml)
        }
    }

    /// Format a single amount: "250 ml" or "8 fl oz". Imperial always shows a whole number of fl oz.
    public static func formatAmount(ml: Double, system: VolumeSystem) -> String {
        switch system {
        case .metric:
            return "\(Int(ml.rounded())) ml"
        case .imperial:
            return "\(formatFluidOunces(fluidOunces(fromML: ml))) fl oz"
        }
    }

    /// Format a running total or a goal: "1.2 L" or "108 fl oz".
    public static func formatTotal(ml: Double, system: VolumeSystem) -> String {
        switch system {
        case .metric:
            return String(format: "%.1f L", litres(fromML: ml))
        case .imperial:
            return "\(formatFluidOunces(fluidOunces(fromML: ml))) fl oz"
        }
    }

    /// Spoken form for VoiceOver: "250 millilitres" / "8 fluid ounces".
    public static func spokenAmount(ml: Double, system: VolumeSystem) -> String {
        switch system {
        case .metric:
            return "\(Int(ml.rounded())) millilitres"
        case .imperial:
            return "\(formatFluidOunces(fluidOunces(fromML: ml))) fluid ounces"
        }
    }

    /// Spoken total/goal: "1.2 litres" / "108 fluid ounces".
    public static func spokenTotal(ml: Double, system: VolumeSystem) -> String {
        switch system {
        case .metric:
            return String(format: "%.1f litres", litres(fromML: ml))
        case .imperial:
            return spokenAmount(ml: ml, system: .imperial)
        }
    }

    /// "<total> / <goal> L" (metric, 1 dp, Locale.US — byte-identical to the Android twin) or
    /// "<total> / <goal> fl oz" when Imperial is on.
    public static func cardValueString(totalML: Double, goalML: Int,
                                       system: VolumeSystem = .metric) -> String {
        switch system {
        case .metric:
            return String(format: "%.1f / %.1f L", litres(fromML: totalML), litres(fromML: Double(goalML)))
        case .imperial:
            let t = formatFluidOunces(fluidOunces(fromML: totalML))
            let g = formatFluidOunces(fluidOunces(fromML: Double(goalML)))
            return "\(t) / \(g) fl oz"
        }
    }

    /// The three metric chips (Sip / Cup / Bottle) or the four imperial ones (8 / 12 / 16 / 20 fl oz).
    public static func quickAmounts(system: VolumeSystem) -> [QuickAmount] {
        switch system {
        case .metric:
            return [
                QuickAmount(title: "Sip", ml: sipML),
                QuickAmount(title: "Cup", ml: cupML),
                QuickAmount(title: "Bottle", ml: bottleML),
            ]
        case .imperial:
            return imperialQuickAddFlOz.map {
                QuickAmount(title: "\($0) fl oz", ml: millilitres(fromFluidOunces: Double($0)))
            }
        }
    }

    /// Caption under the quick-add row, listing each chip's size in the current unit.
    public static func quickAmountsCaption(system: VolumeSystem) -> String {
        switch system {
        case .metric:
            return quickAmounts(system: .metric)
                .map { "\($0.title) \(formatAmount(ml: Double($0.ml), system: .metric))" }
                .joined(separator: " · ")
        case .imperial:
            return quickAmounts(system: .imperial).map(\.title).joined(separator: " · ")
        }
    }

    /// Amount-sheet step in the display unit (10 ml, or 1 fl oz).
    public static func amountStep(system: VolumeSystem) -> Double {
        system == .imperial ? 1 : 10
    }

    /// Amount-sheet bounds in the display unit (10 ml…3 L, or 1…100 fl oz).
    public static func amountRange(system: VolumeSystem) -> (min: Double, max: Double) {
        switch system {
        case .metric:   return (10, 3000)
        case .imperial: return (1, 100)
        }
    }

    /// Format a fl oz magnitude as a whole number (nearest ounce). Totals, goals, and drinks all use this
    /// so Imperial never shows a decimal like "130.2 fl oz".
    public static func formatFluidOunces(_ oz: Double) -> String {
        guard oz.isFinite else { return "0" }
        return "\(Int(oz.rounded()))"
    }

    /// Fraction of the goal met (0…1, clamped) for the progress ring.
    public static func fraction(totalML: Double, goalML: Int) -> Double {
        guard goalML > 0 else { return 0 }
        return min(1.0, max(0.0, totalML / Double(goalML)))
    }
}
