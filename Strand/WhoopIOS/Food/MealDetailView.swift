#if os(iOS)
import SwiftUI
import Charts
import FoodLog

/// A logged meal: the photo with its labels, carbs/sugar first, items, an optional glucose-after-meal
/// chart (real Apple Health samples only), edit and delete.
struct MealDetailView: View {
    let mealID: UUID
    @EnvironmentObject private var repo: Repository
    @ObservedObject private var food = FoodLogController.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.whoopleRestyleActive) private var whoopleRestyleActive
    @AppStorage(FoodSettingsKeys.mealCarbThreshold) private var carbThreshold = FoodSettingsKeys.mealCarbThresholdDefault
    @State private var editItems: [MealItem] = []
    @State private var showAdjust = false
    @State private var confirmDelete = false
    @State private var glucose: [GlucoseAfterMealReader.Point] = []
    @State private var pinsShown = false

    private var meal: Meal? { food.meals.first { $0.id == mealID } }

    var body: some View {
        Group {
            if whoopleRestyleActive {
                WhooplePushPageShell(contextLine: "MEAL") { mealScroll }
            } else {
                mealScroll
                    .background(WhoopIOSDesign.pageBackground.ignoresSafeArea())
                    .navigationTitle("Meal")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar(.visible, for: .navigationBar)
                    .toolbarColorScheme(nil, for: .navigationBar)
            }
        }
        .sheet(isPresented: $showAdjust, onDismiss: saveEdits) {
            FoodAdjustView(items: $editItems, table: food.table)
        }
        .confirmationDialog("Delete this meal?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete meal", role: .destructive) {
                if let meal { Task { await food.delete(meal, repo: repo); dismiss() } }
            }
        }
        .task(id: mealID) {
            pinsShown = true
            #if DEBUG
            if FoodDemo.isActive { return }
            #endif
            if let meal { glucose = await GlucoseAfterMealReader().points(around: meal.date) }
        }
    }

    private var mealScroll: some View {
        ScrollView {
            if let meal {
                VStack(alignment: .leading, spacing: 18) {
                    hero(meal)
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("\(meal.type.title) · \(meal.date.formatted(date: .abbreviated, time: .shortened))")
                                .font(WhoopType.caption(13))
                                .foregroundStyle(WhoopIOSDesign.inkSecondary(colorScheme, whoople: whoopleRestyleActive))
                            Spacer()
                            if meal.isOverCarbThreshold(carbThreshold) { FoodCarbFlag(threshold: carbThreshold) }
                        }
                        Text(meal.title).font(WhoopType.title(22))
                            .foregroundStyle(WhoopIOSDesign.inkValue(colorScheme, whoople: whoopleRestyleActive))
                            .fixedSize(horizontal: false, vertical: true)
                        FoodMacroLead(n: meal.totals, size: 34)
                        FoodMacroSplitBar(n: meal.totals)
                    }
                    .foodCard()
                    items(meal)
                    if glucose.count >= GlucoseAfterMealReader.minimumSamples {
                        FoodGlucoseChart(points: glucose, mealDate: meal.date)
                    }
                    HStack(spacing: 12) {
                        Button { editItems = meal.items; showAdjust = true } label: {
                            Text("Adjust").font(WhoopType.cardTitle(16))
                                .foregroundStyle(whoopleRestyleActive ? WhoopleRestylePalette.primaryText(colorScheme) : .white)
                                .frame(maxWidth: .infinity).frame(height: 50)
                                .background(Capsule().fill(WhoopIOSDesign.cardRaised))
                        }
                        Button(role: .destructive) { confirmDelete = true } label: {
                            Text("Delete").font(WhoopType.cardTitle(16)).foregroundStyle(WhoopIOSDesign.textBody)
                                .frame(maxWidth: .infinity).frame(height: 50)
                                .background(Capsule().stroke(Color.white.opacity(0.15)))
                        }
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, whoopleRestyleActive ? 0 : WhoopIOSDesign.pageMargin)
                .padding(.bottom, whoopleRestyleActive ? 24 : 120)
            } else {
                Text("Meal not found")
                    .foregroundStyle(WhoopIOSDesign.inkSecondary(colorScheme, whoople: whoopleRestyleActive))
                    .padding(.top, 80)
            }
        }
        .scrollIndicators(.hidden)
    }

    private func hero(_ meal: Meal) -> some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack(alignment: .topLeading) {
                FoodPhoto(url: food.photoURL(for: meal)).frame(width: size.width, height: size.height)
                if let img = food.photoURL(for: meal).flatMap({ UIImage(contentsOfFile: $0.path) }) {
                    let placed = FoodPinLayout.place(meal.items.map { pt($0.pin, img.size, size) }, in: size, topInset: 8)
                    ForEach(Array(meal.items.enumerated()), id: \.element.id) { i, item in
                        if item.pin != nil {
                            Path { p in p.move(to: placed[i].dot); p.addLine(to: placed[i].label) }
                                .stroke(Color.white.opacity(0.8), lineWidth: 1)
                            Circle().fill(.white).frame(width: 8, height: 8).position(placed[i].dot)
                            FoodGlassLabel(item: item).position(placed[i].label)
                        }
                    }
                }
            }
        }
        .frame(height: food.photoURL(for: meal) == nil ? 0 : 300)
        .clipShape(RoundedRectangle(cornerRadius: FoodStyle.cardRadius, style: .continuous))
        .shadow(color: FoodStyle.shadow, radius: 18, y: 10)
    }

    private func pt(_ p: NormalizedPoint?, _ img: CGSize, _ size: CGSize) -> CGPoint {
        let p = p ?? NormalizedPoint(x: 0.5, y: 0.5)
        let scale = max(size.width / max(img.width, 1), size.height / max(img.height, 1))
        let dw = img.width * scale, dh = img.height * scale
        return CGPoint(x: (size.width - dw) / 2 + CGFloat(p.x) * dw, y: (size.height - dh) / 2 + CGFloat(p.y) * dh)
    }

    private func items(_ meal: Meal) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            FoodSectionHeader(title: "Items", trailing: "\(Int(meal.totalGrams.rounded())) g").padding(.bottom, 10)
            ForEach(meal.items) { item in
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.name).font(WhoopType.cardTitle(15))
                            .foregroundStyle(WhoopIOSDesign.inkValue(colorScheme, whoople: whoopleRestyleActive))
                        Text("\(Int(item.grams.rounded())) g").font(WhoopType.caption()).foregroundStyle(WhoopIOSDesign.textTertiary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(WhoopleFoodFormat.carbsBadge(item.nutrients.carbs))
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(WhoopleApexTheme.ink)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 8).fill(WhoopleApexTheme.stone))
                        Text(WhoopleFoodFormat.sugarBadge(item.nutrients.sugar))
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 8).fill(WhoopleApexTheme.ink))
                    }
                }
                .padding(.vertical, 10)
                if item.id != meal.items.last?.id { Divider().overlay(Color.white.opacity(0.06)) }
            }
        }
        .foodCard()
    }

    private func saveEdits() {
        guard var m = meal, m.items != editItems, !editItems.isEmpty else { return }
        m.items = editItems
        Task { await food.update(m, repo: repo) }
    }
}

/// Blood glucose from Apple Health around the meal, drawn left to right. Only built from real samples.
struct FoodGlucoseChart: View {
    let points: [GlucoseAfterMealReader.Point]
    let mealDate: Date
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var reveal: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            FoodSectionHeader(title: "Glucose after meal", trailing: "Apple Health · mg/dL")
            Chart {
                RuleMark(x: .value("Meal", mealDate))
                    .foregroundStyle(WhoopIOSDesign.textTertiary)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                ForEach(points) { p in
                    LineMark(x: .value("Time", p.date), y: .value("mg/dL", p.mgdl))
                        .interpolationMethod(.monotone)
                        .foregroundStyle(FoodStyle.carbs)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                }
            }
            .chartYAxis { AxisMarks(position: .trailing) }
            .frame(height: 160)
            .mask(alignment: .leading) {
                GeometryReader { g in Rectangle().frame(width: g.size.width * reveal) }
            }
            .onAppear {
                if reduceMotion { reveal = 1 } else { withAnimation(.easeOut(duration: 1.1)) { reveal = 1 } }
            }
            if let peak = points.max(by: { $0.mgdl < $1.mgdl }) {
                Text("Peak \(Int(peak.mgdl)) mg/dL, \(Int(peak.date.timeIntervalSince(mealDate) / 60)) min after eating")
                    .font(WhoopType.caption(12)).foregroundStyle(WhoopIOSDesign.textSecondary)
            }
        }
        .foodCard()
    }
}
#endif
