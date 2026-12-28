#if os(iOS)
import Combine
import Foundation
import SwiftUI
import FoodLog
import WhoopStore

/// Loads the shared day snapshot every Apex screen reads. Demo mode pins the mockup numbers.
@MainActor
final class WhoopleApexDayModel: ObservableObject {
    @Published var scores = WhoopleDayScores.Snapshot(
        todayRow: nil, sleepDay: nil, recoveryDay: nil,
        sleepPerf: nil, recovery: nil, strain: nil, steps: nil,
        sleepCarriedForward: false, recoveryCarriedForward: false
    )
    @Published var glucoseMgdl: Double?
    @Published var questions = WhoopleTwentyQuestions.Inputs()

    func reload(repo: Repository, food: FoodLogController) async {
        food.reload()
        let todayKey = Repository.localDayKey(Repository.logicalDay(Date()))
        let restByDay = await WhoopleDayScores.sleepPerformanceByDay(repo: repo)
        scores = WhoopleDayScores.resolve(
            days: repo.days,
            today: repo.days.first(where: { $0.day == todayKey }),
            todayKey: todayKey,
            demo: WhoopleRestyleDemo.dayScoreDemo,
            sleepPerformanceByDay: restByDay
        )
        if WhoopleRestyleDemo.isActive {
            questions = WhoopleTwentyQuestions.demo
            glucoseMgdl = WhoopleApexAppearance.isEveningHour() ? 102 : 104
            return
        }
        let totals = food.totals(on: Date())
        let sleepDay = scores.sleepDay
        let usual = WhoopleTwentyQuestions.usualSleepMinutes(
            days: repo.days.suffix(14).compactMap(\.totalSleepMin)
        )
        let glucose = await GlucoseAfterMealReader().latestMgdl()
        glucoseMgdl = glucose
        questions = WhoopleTwentyQuestions.Inputs(
            sleepMin: sleepDay?.totalSleepMin,
            usualSleepMin: usual,
            recovery: scores.recovery,
            hrv: sleepDay?.avgHrv ?? scores.recoveryDay?.avgHrv,
            usualHrv: averageHrv(repo.days),
            deepMin: sleepDay?.deepMin,
            strain: scores.strain,
            steps: scores.steps ?? scores.todayRow?.steps,
            glucoseMgdl: glucose,
            sugarG: totals.sugar,
            carbsG: totals.carbs,
            ouraSleepMin: sleepDay?.totalSleepMin,
            watchSleepMin: sleepDay?.totalSleepMin,
            ouraHrv: sleepDay?.avgHrv,
            watchHrv: sleepDay?.avgHrv,
            ouraSteps: scores.steps,
            watchSteps: scores.steps,
            ouraDeepMin: sleepDay?.deepMin,
            watchDeepMin: sleepDay?.deepMin
        )
    }

    private func averageHrv(_ days: [DailyMetric]) -> Double? {
        let vals = days.suffix(35).compactMap(\.avgHrv)
        guard !vals.isEmpty else { return nil }
        return vals.reduce(0, +) / Double(vals.count)
    }
}

extension View {
    /// Reload the Apex day snapshot on appear and whenever Repository publishes a refresh.
    func whoopleApexReloadDay(
        _ day: WhoopleApexDayModel,
        repo: Repository,
        food: FoodLogController
    ) -> some View {
        modifier(WhoopleApexReloadDayModifier(day: day, repo: repo, food: food))
    }
}

private struct WhoopleApexReloadDayModifier: ViewModifier {
    @ObservedObject var day: WhoopleApexDayModel
    @ObservedObject var repo: Repository
    var food: FoodLogController

    func body(content: Content) -> some View {
        content
            .task(id: repo.refreshSeq) {
                await day.reload(repo: repo, food: food)
            }
            .onChange(of: repo.days) { _, _ in
                Task { await day.reload(repo: repo, food: food) }
            }
            .onReceive(repo.objectWillChange.debounce(for: .milliseconds(80), scheduler: RunLoop.main)) { _ in
                Task { @MainActor in
                    await day.reload(repo: repo, food: food)
                }
            }
    }
}
#endif
