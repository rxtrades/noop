#if os(iOS)
import SwiftUI
import FoodLog
import StrandDesign

/// Food tab: log a meal, today's photo-backed meal cards, the day so far against targets, a 7-day carbs
/// chart and a strip of recent meals.
struct WhoopFoodTabView: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var repo: Repository
    @ObservedObject private var food = FoodLogController.shared
    @AppStorage(FoodSettingsKeys.dailyCarbTarget) private var dailyCarbTarget: Double = 0
    @AppStorage(FoodSettingsKeys.mealCarbThreshold) private var carbThreshold = FoodSettingsKeys.mealCarbThresholdDefault
    @State private var captureSource: FoodCaptureSource?
    @State private var openedMeal: UUID?
    @State private var visible = false

    private var today: [Meal] { food.meals(on: Date()) }
    private var totals: Nutrients { food.totals(on: Date()) }

    private var heroTotals: Nutrients {
        guard WhoopleRestyleDemo.isActive else { return totals }
        return Nutrients(
            carbs: WhoopleRestyleDemo.demoCarbsG,
            sugar: WhoopleRestyleDemo.demoSugarG,
            fiber: WhoopleRestyleDemo.demoFiberG,
            protein: totals.protein,
            fat: totals.fat
        )
    }
    private var earlier: [Meal] {
        let cal = Calendar.current
        return Array(food.meals.filter { !cal.isDateInToday($0.date) }.prefix(10))
    }

    @Environment(\.whoopleTabBarBottomInset) private var tabBarInset

    var body: some View {
        GeometryReader { geo in
            let sheetTop = geo.size.height * 0.48
            ZStack(alignment: .top) {
                WhoopleHeroBackground().ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        header
                        WhoopleGlassCard {
                            FoodDaySoFarGlass(totals: heroTotals, target: effectiveTarget)
                        }
                        Spacer(minLength: geo.size.height - sheetTop + 20)
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 8)
                }
                .scrollIndicators(.hidden)

                VStack {
                    Spacer(minLength: 0)
                    WhoopleCreamSheet {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 14) {
                                HStack {
                                    Text("Today, \(today.count) \(today.count == 1 ? "meal" : "meals")")
                                        .font(WhoopType.labelCaps()).textCase(.uppercase)
                                        .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                                    Spacer()
                                    Button { captureSource = .library } label: {
                                        Text("Add from photos")
                                            .font(WhoopType.caption(12))
                                            .foregroundStyle(WhoopleRestylePalette.accentCyan)
                                    }
                                    .buttonStyle(.plain)
                                }
                                todaySection
                                if !earlier.isEmpty { recentStrip }
                                Text("Estimates from photos and USDA FoodData Central averages. Check portions, especially for carbs.")
                                    .font(WhoopType.caption(11))
                                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                                    .fixedSize(horizontal: false, vertical: true)
                                Color.clear.frame(height: WhoopleRestyleChromeMetrics.scrollBottomPadding)
                            }
                        }
                        .scrollIndicators(.hidden)
                    }
                .frame(height: max(240, geo.size.height - sheetTop - tabBarInset))
                }
                .padding(.bottom, tabBarInset)
            }
        }
        .background(WhoopleRestylePalette.canvasBackground(colorScheme).ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            food.reload()
            visible = true
            if WhoopleRestyleDemo.isActive, dailyCarbTarget <= 0 { dailyCarbTarget = 150 }
        }
        .foodCapture(source: $captureSource) { meal in openedMeal = meal.id }
        .navigationDestination(item: $openedMeal) { MealDetailView(mealID: $0) }
    }

    private var effectiveTarget: Double {
        if dailyCarbTarget > 0 { return dailyCarbTarget }
        return WhoopleRestyleDemo.isActive ? 150 : 0
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Food").font(WhoopType.title(30)).foregroundStyle(.white)
                Text(Date.now.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                    .font(WhoopType.caption(13)).foregroundStyle(.white.opacity(0.75))
            }
            Spacer()
            NavigationLink { FoodSettingsView() } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(WhoopleRestylePalette.glassFill(colorScheme)))
            }
            .accessibilityLabel("Food settings")
        }
    }

    @ViewBuilder private var todaySection: some View {
        if today.isEmpty {
            Button { captureSource = .camera } label: {
                Text("No meals yet today. Snap your plate and the carbs and sugar add up here.")
                    .font(WhoopType.body(14))
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(Color.white.opacity(colorScheme == .dark ? 0.06 : 0.55))
                            .overlay(RoundedRectangle(cornerRadius: 22).stroke(WhoopleRestylePalette.glassBorder(colorScheme).opacity(0.35), lineWidth: 0.6))
                    )
            }
            .buttonStyle(.plain)
        } else {
            ForEach(today.reversed()) { meal in
                NavigationLink { MealDetailView(mealID: meal.id) } label: {
                    FoodMealRestyleRow(meal: meal, photoURL: food.photoURL(for: meal), threshold: carbThreshold)
                }
                .buttonStyle(.plain)
                .opacity(1)
            }
        }
    }

    private var recentStrip: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recent meals")
                .font(WhoopType.labelCaps()).textCase(.uppercase)
                .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
            ScrollView(.horizontal) {
                HStack(spacing: 12) {
                    ForEach(earlier) { meal in
                        NavigationLink { MealDetailView(mealID: meal.id) } label: {
                            FoodRecentTile(meal: meal, photoURL: food.photoURL(for: meal))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }
}

/// Day-so-far summary for the glass hero card on the Food tab.
struct FoodDaySoFarGlass: View {
    @Environment(\.colorScheme) private var colorScheme
    let totals: Nutrients
    let target: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Day so far")
                    .font(WhoopType.labelCaps()).textCase(.uppercase)
                    .foregroundStyle(.white.opacity(0.85))
                Spacer()
                if target > 0 {
                    Text("Target \(Int(target)) g carbs")
                        .font(WhoopType.caption(11))
                        .foregroundStyle(.white.opacity(0.7))
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                metricCol("CARBS", totals.carbs)
                metricCol("SUGAR", totals.sugar)
                metricCol("NET CARBS", totals.netCarbs)
            }
            FoodPillBar(fraction: target > 0 ? min(1, totals.carbs / target) : 0, tint: .white, height: 6, delay: 0)
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Carbs \(FoodStyle.grams(totals.carbs)) of \(Int(target)) g")
                        .font(WhoopType.caption(11)).foregroundStyle(.white.opacity(0.75))
                    Text("Fiber \(FoodStyle.grams(totals.fiber)) g")
                        .font(WhoopType.caption(11)).foregroundStyle(.white.opacity(0.7))
                }
                Spacer()
                Text("Sugar is \(Int((totals.carbs > 0 ? totals.sugar / totals.carbs * 100 : 0).rounded()))% of carbs")
                    .font(WhoopType.caption(11)).foregroundStyle(.white.opacity(0.65))
                    .multilineTextAlignment(.trailing)
            }
        }
    }

    private func metricCol(_ title: String, _ v: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(WhoopType.caption(10)).foregroundStyle(.white.opacity(0.65))
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(FoodStyle.grams(v)).font(WhoopType.metric(28)).foregroundStyle(.white)
                Text("g").font(WhoopType.caption(12)).foregroundStyle(.white.opacity(0.7))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Neutral meal thumbnail for Whoople restyle rows (sand tile + fork.knife).
struct WhoopleFoodMealThumb: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(WhoopleRestylePalette.heroAmberSoft.opacity(0.92))
            Image(systemName: "fork.knife")
                .font(.system(size: 24, weight: .medium))
                .foregroundStyle(WhoopleRestylePalette.ink.opacity(0.45))
        }
    }
}

/// Horizontal meal row (mockup 03): photo, title, carbs and sugar pills on every entry.
struct FoodMealRestyleRow: View {
    @Environment(\.colorScheme) private var colorScheme
    let meal: Meal
    let photoURL: URL?
    let threshold: Double

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            WhoopleFoodMealThumb()
                .frame(width: 88, height: 88)
            VStack(alignment: .leading, spacing: 6) {
                Text(meal.title)
                    .font(WhoopType.cardTitle(15))
                    .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(meal.type.title), \(meal.date.formatted(date: .omitted, time: .shortened))")
                    .font(WhoopType.caption(11))
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                if meal.isOverCarbThreshold(threshold) {
                    Text("Over \(Int(threshold)) g carbs")
                        .font(WhoopType.caption(11))
                        .foregroundStyle(FoodStyle.flag)
                }
                HStack(spacing: 8) {
                    macroPill("Carbs \(FoodStyle.grams(meal.totals.carbs)) g", WhoopleRestylePalette.ink, lightText: false)
                    macroPill("Sugar \(FoodStyle.grams(meal.totals.sugar)) g", WhoopleRestylePalette.heroAmberSoft, lightText: true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.white.opacity(colorScheme == .dark ? 0.06 : 0.72))
                .overlay(RoundedRectangle(cornerRadius: 22).stroke(WhoopleRestylePalette.glassBorder(colorScheme).opacity(0.35), lineWidth: 0.6))
        )
        .opacity(1)
    }

    private func macroPill(_ text: String, _ fill: Color, lightText: Bool) -> some View {
        Text(text)
            .font(WhoopType.caption(10))
            .foregroundStyle(lightText ? WhoopleRestylePalette.ink : .white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(fill.opacity(lightText ? 0.85 : 1)))
            .lineLimit(1)
    }
}

/// "Log a meal" camera card (Food tab and Home). Camera when available, photo library otherwise.
struct FoodLogMealCard: View {
    @Binding var source: FoodCaptureSource?
    var compact = false

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(Color.white).frame(width: compact ? 48 : 56, height: compact ? 48 : 56)
                Image(systemName: "camera.fill").font(.system(size: compact ? 19 : 22, weight: .semibold)).foregroundStyle(.black)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("Log a meal").font(WhoopType.cardTitle(compact ? 17 : 19)).foregroundStyle(.white)
                Text("Snap your plate to see carbs and sugar")
                    .font(WhoopType.caption(12)).foregroundStyle(WhoopIOSDesign.textSecondary)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            Button { source = .library } label: {
                Image(systemName: "photo.on.rectangle").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 40, height: 40).background(Circle().fill(WhoopIOSDesign.cardRaised))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Choose a meal photo")
        }
        .contentShape(Rectangle())
        .onTapGesture { source = .camera }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isButton)
        .foodCard(padding: compact ? 14 : 18)
    }
}

/// Day so far: carbs vs the optional daily target, sugar and net carbs as shares of carbs, then minor macros.
struct FoodDaySoFar: View {
    let totals: Nutrients
    let target: Double
    let mealCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            FoodSectionHeader(title: "Day so far", trailing: target > 0 ? "Target \(Int(target)) g carbs" : nil)
            FoodMacroLead(n: totals, size: 32)
            VStack(spacing: 10) {
                bar("Carbs", totals.carbs, of: target > 0 ? target : nil, tint: FoodStyle.carbs, delay: 0)
                bar("Sugar", totals.sugar, of: totals.carbs > 0 ? totals.carbs : nil, tint: FoodStyle.sugar, delay: 0.1,
                    caption: "of carbs")
                bar("Net carbs", totals.netCarbs, of: totals.carbs > 0 ? totals.carbs : nil, tint: FoodStyle.netCarbs, delay: 0.2,
                    caption: "of carbs")
            }
            if target <= 0 {
                Text("Set a daily carb target in Food settings to track against it.")
                    .font(WhoopType.caption()).foregroundStyle(WhoopIOSDesign.textTertiary)
            }
        }
        .foodCard()
    }

    @ViewBuilder
    private func bar(_ title: String, _ value: Double, of total: Double?, tint: Color, delay: Double, caption: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title).font(WhoopType.rowCaps(12)).foregroundStyle(WhoopIOSDesign.textBody)
                Spacer()
                if let total {
                    let pct = Int((value / total * 100).rounded())
                    Text(caption == nil ? "\(FoodStyle.grams(value)) / \(Int(total)) g" : "\(pct)% \(caption!)")
                        .font(WhoopType.caption(11)).foregroundStyle(value > total ? FoodStyle.flag : WhoopIOSDesign.textSecondary)
                        .monospacedDigit()
                } else {
                    Text("\(FoodStyle.grams(value)) g").font(WhoopType.caption(11)).foregroundStyle(WhoopIOSDesign.textSecondary)
                }
            }
            FoodPillBar(fraction: total.map { value / max($0, 1) } ?? 0,
                        tint: (total != nil && value > total!) ? FoodStyle.flag : tint, height: 8, delay: delay)
        }
    }
}

/// Photo-backed meal card.
struct FoodMealCard: View {
    let meal: Meal
    let photoURL: URL?
    let threshold: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topLeading) {
                FoodPhoto(url: photoURL).frame(height: photoURL == nil ? 84 : 180).frame(maxWidth: .infinity)
                LinearGradient(colors: [.black.opacity(0.45), .clear], startPoint: .top, endPoint: .center)
                HStack(spacing: 8) {
                    chip(meal.type.title.uppercased())
                    chip(meal.date.formatted(date: .omitted, time: .shortened))
                    Spacer()
                    if meal.isOverCarbThreshold(threshold) { FoodCarbFlag(threshold: threshold) }
                }
                .padding(14)
            }
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: FoodStyle.cardRadius, topTrailingRadius: FoodStyle.cardRadius,
                                              style: .continuous))
            VStack(alignment: .leading, spacing: 12) {
                Text(meal.title).font(WhoopType.cardTitle(17)).foregroundStyle(.white).lineLimit(2)
                FoodMacroLead(n: meal.totals, size: 26)
            }
            .padding(18)
        }
        .background(
            RoundedRectangle(cornerRadius: FoodStyle.cardRadius, style: .continuous).fill(WhoopIOSDesign.card)
                .shadow(color: FoodStyle.shadow, radius: 18, y: 10)
        )
        .overlay(RoundedRectangle(cornerRadius: FoodStyle.cardRadius, style: .continuous).stroke(Color.white.opacity(0.06), lineWidth: 0.5))
        .contentShape(RoundedRectangle(cornerRadius: FoodStyle.cardRadius, style: .continuous))
    }

    private func chip(_ t: String) -> some View {
        Text(t).font(WhoopType.caption(11)).tracking(0.6).foregroundStyle(.white)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(.ultraThinMaterial, in: Capsule())
            .environment(\.colorScheme, .dark)
            .lineLimit(1).fixedSize()
    }
}

struct FoodRecentTile: View {
    let meal: Meal
    let photoURL: URL?
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            FoodPhoto(url: photoURL).frame(width: 132, height: 96)
                .clipShape(RoundedRectangle(cornerRadius: FoodStyle.innerRadius, style: .continuous))
            Text(meal.title).font(WhoopType.rowCaps(12)).foregroundStyle(.white).lineLimit(1)
            Text("\(FoodStyle.grams(meal.totals.carbs)) g carbs · \(FoodStyle.grams(meal.totals.sugar)) g sugar")
                .font(WhoopType.caption(11)).foregroundStyle(FoodStyle.carbs).brightness(0.1).lineLimit(1)
            Text(meal.date.formatted(.dateTime.weekday(.abbreviated).hour().minute()))
                .font(WhoopType.caption(10)).foregroundStyle(WhoopIOSDesign.textTertiary)
        }
        .frame(width: 132)
    }
}

/// Last 7 days of carbs as pill columns that grow left to right; the optional target is a dashed line.
struct FoodWeekCarbsChart: View {
    let meals: [Meal]
    let target: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    private var days: [(label: String, carbs: Double, isToday: Bool)] {
        let cal = Calendar.current
        let totals = FoodDay.totalsByDay(meals)
        return (0..<7).reversed().map { back in
            let d = cal.date(byAdding: .day, value: -back, to: Date())!
            return (d.formatted(.dateTime.weekday(.narrow)), totals[FoodDay.dayKey(d)]?.carbs ?? 0, back == 0)
        }
    }

    var body: some View {
        let data = days
        let peak = max(data.map(\.carbs).max() ?? 0, target, 1)
        VStack(alignment: .leading, spacing: 14) {
            FoodSectionHeader(title: "Carbs · 7 days",
                              trailing: "avg \(Int((data.map(\.carbs).reduce(0, +) / 7).rounded())) g")
            GeometryReader { geo in
                let h = geo.size.height
                ZStack(alignment: .bottom) {
                    if target > 0 {
                        Path { p in
                            let y = h - h * CGFloat(target / peak)
                            p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: geo.size.width, y: y))
                        }
                        .stroke(WhoopIOSDesign.textTertiary, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    }
                    HStack(alignment: .bottom, spacing: 10) {
                        ForEach(Array(data.enumerated()), id: \.offset) { i, d in
                            Capsule()
                                .fill(d.carbs > 0 ? (target > 0 && d.carbs > target ? FoodStyle.flag : FoodStyle.carbs)
                                                  : WhoopIOSDesign.ringTrack)
                                .opacity(d.isToday ? 1 : 0.75)
                                .frame(height: max(6, h * CGFloat(d.carbs / peak) * (shown ? 1 : 0)))
                                .frame(maxWidth: .infinity)
                                .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.8).delay(Double(i) * 0.06),
                                           value: shown)
                        }
                    }
                }
            }
            .frame(height: 96)
            HStack(spacing: 10) {
                ForEach(Array(data.enumerated()), id: \.offset) { _, d in
                    Text(d.label).font(WhoopType.caption(10))
                        .foregroundStyle(d.isToday ? .white : WhoopIOSDesign.textTertiary)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .foodCard()
        .onAppear { shown = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Carbs over the last 7 days")
    }
}
#endif
