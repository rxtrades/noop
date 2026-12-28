import Foundation
import WhoopStore

extension WhoopleDayScores {
    /// Merged imported + computed `sleep_performance` (same source as Today Rest).
    @MainActor
    static func sleepPerformanceByDay(repo: Repository) async -> [String: Double] {
        let series = await repo.exploreSeries(key: "sleep_performance", source: "my-whoop")
        return Dictionary(series.map { ($0.day, $0.value) }, uniquingKeysWith: { _, last in last })
    }
}