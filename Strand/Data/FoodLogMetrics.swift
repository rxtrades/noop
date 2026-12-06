import Foundation
import WhoopStore

// MARK: - Food log → metricSeries
//
// The photo food log keeps its meals (items, grams, photos) in its own store; this is only the bridge
// that publishes each local day's TOTALS into the tall metric table so Explore, Compare, Insights and
// the correlation scan see them. Mirrors MoodStore: a dedicated source id, so a nutrition-CSV re-import
// or Apple Health import can never clobber food-log rows (and vice versa). Keys match the CSV import
// (`calories_in`, `protein_g`, `carbs_g`, `fat_g`) plus `sugar_g` and `fiber_g`.

enum FoodLogMetrics {
    /// Dedicated source id for food-log daily totals.
    static let deviceId = "noop-food"
    /// Every key the food log writes. A day with no meals has all of them removed.
    static let keys = ["carbs_g", "sugar_g", "fiber_g", "protein_g", "fat_g", "calories_in"]
}

extension Repository {
    /// Replace one local day's food-log totals. Empty `values` (the last meal of the day was deleted)
    /// removes that day's rows instead of leaving stale zeros behind.
    func publishFoodLogDay(day: String, values: [String: Double]) async {
        guard let store = await storeHandle() else { return }
        if values.isEmpty {
            for key in FoodLogMetrics.keys {
                _ = try? await store.deleteMetricSeriesPoint(deviceId: FoodLogMetrics.deviceId, day: day, key: key)
            }
            return
        }
        let points = values.map { MetricPoint(day: day, key: $0.key, value: $0.value) }
        _ = try? await store.upsertMetricSeries(points, deviceId: FoodLogMetrics.deviceId)
    }
}
