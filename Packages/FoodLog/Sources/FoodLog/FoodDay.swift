import Foundation

/// Per-day totals and their projection onto the app's long-format metric store.
public enum FoodDay {
    /// Metric-series source for meals logged in the app (distinct from the CSV import's "nutrition-csv"
    /// so a re-import can never overwrite logged meals and vice versa).
    public static let sourceId = "noop-food"

    /// Keys mirror the CSV importer's (calories_in / protein_g / carbs_g / fat_g) plus sugar and fiber.
    public enum Keys {
        public static let caloriesIn = "calories_in"
        public static let protein = "protein_g"
        public static let carbs = "carbs_g"
        public static let fat = "fat_g"
        public static let sugar = "sugar_g"
        public static let fiber = "fiber_g"
        public static let all = [carbs, sugar, fiber, protein, fat, caloriesIn]
    }

    public static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Sum every meal's totals by local calendar day ("yyyy-MM-dd").
    public static func totalsByDay(_ meals: [Meal], calendar: Calendar = .current) -> [String: Nutrients] {
        var out: [String: Nutrients] = [:]
        for m in meals { out[dayKey(m.date, calendar: calendar), default: .zero] = out[dayKey(m.date, calendar: calendar), default: .zero] + m.totals }
        return out
    }

    /// (key, value) pairs for one day's totals, in `Keys.all` order.
    public static func metricValues(_ n: Nutrients) -> [(key: String, value: Double)] {
        [(Keys.carbs, n.carbs), (Keys.sugar, n.sugar), (Keys.fiber, n.fiber),
         (Keys.protein, n.protein), (Keys.fat, n.fat), (Keys.caloriesIn, n.kcal)]
    }

    /// Progress toward a daily target, 0…∞ (nil when no target is set).
    public static func progress(_ value: Double, target: Double) -> Double? {
        target > 0 ? max(0, value) / target : nil
    }
}
