#if os(iOS)
import SwiftUI
import FoodLog

/// Home: "Log a meal" camera card plus today's carbs so far, when anything is logged.
struct FoodHomeCard: View {
    @ObservedObject private var food = FoodLogController.shared
    @State private var source: FoodCaptureSource?
    @State private var opened: UUID?

    var body: some View {
        let totals = food.totals(on: Date())
        let count = food.meals(on: Date()).count
        VStack(spacing: 10) {
            FoodLogMealCard(source: $source, compact: true)
            if count > 0 {
                HStack(spacing: 0) {
                    stat("CARBS TODAY", totals.carbs, FoodStyle.carbs)
                    stat("SUGAR", totals.sugar, FoodStyle.sugar)
                    stat("NET CARBS", totals.netCarbs, FoodStyle.netCarbs)
                }
                .padding(.horizontal, 18).padding(.vertical, 14)
                .background(RoundedRectangle(cornerRadius: FoodStyle.innerRadius, style: .continuous).fill(WhoopIOSDesign.card))
            }
        }
        .foodCapture(source: $source) { opened = $0.id }
        .navigationDestination(item: $opened) { MealDetailView(mealID: $0) }
    }

    private func stat(_ t: String, _ v: Double, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(t).font(WhoopType.caption(10)).tracking(1).foregroundStyle(WhoopIOSDesign.textSecondary).lineLimit(1)
                .minimumScaleFactor(0.8)
            Text("\(FoodStyle.grams(v)) g").font(WhoopType.metric(22)).foregroundStyle(c).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
#endif
