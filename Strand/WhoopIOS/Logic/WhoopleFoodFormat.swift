import Foundation

/// Carb and sugar badges shown on every food entry. Both values always appear,
/// even when a meal logged zero grams, so a row never hides one macro.
enum WhoopleFoodFormat {
    static let sugarLimitGrams: Double = 25
    static let carbGoalGrams: Double = 100

    static func grams(_ value: Double) -> String {
        if value >= 10 || value == 0 || value == value.rounded() {
            return "\(Int(value.rounded()))"
        }
        return String(format: "%.1f", value)
    }

    static func carbsBadge(_ gramsValue: Double) -> String {
        "\(grams(gramsValue))g carbs"
    }

    static func sugarBadge(_ gramsValue: Double) -> String {
        "\(grams(gramsValue))g sugar"
    }

    static func kcalLabel(_ kcal: Double) -> String {
        "\(Int(kcal.rounded())) kcal"
    }

    static func sugarLeft(consumed: Double, limit: Double = sugarLimitGrams) -> Double {
        max(0, limit - consumed)
    }

    static func underSugarLimit(consumed: Double, limit: Double = sugarLimitGrams) -> Bool {
        consumed <= limit
    }

    static func progress(consumed: Double, goal: Double) -> Double {
        guard goal > 0 else { return 0 }
        return min(1, max(0, consumed / goal))
    }
}
