#if os(iOS)
import SwiftUI
import FoodLog
import StrandDesign

/// Screen 3: Food log with photo scan, carbs and sugar on every entry.
struct WhoopleApexFoodView: View {
    @Environment(\.colorScheme) private var scheme
    @ObservedObject private var food = FoodLogController.shared
    @State private var captureSource: FoodCaptureSource?
    @State private var openedMeal: UUID?
    @State private var showLunchQuestion = false
    @State private var showManual = false
    @State private var manualItems: [MealItem] = []
    @StateObject private var day = WhoopleApexDayModel()
    @EnvironmentObject private var repo: Repository

    private var meals: [Meal] { food.meals(on: Date()) }
    private var totals: Nutrients {
        if WhoopleRestyleDemo.isActive {
            return Nutrients(carbs: WhoopleRestyleDemo.demoCarbsG, sugar: WhoopleRestyleDemo.demoSugarG, fiber: WhoopleRestyleDemo.demoFiberG)
        }
        return food.totals(on: Date())
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Food")
                        .font(.system(size: 32, weight: .bold))
                        .tracking(-0.9)
                        .foregroundStyle(WhoopleApexTheme.primary(scheme))
                    Spacer()
                    Button { captureSource = .camera } label: {
                        Label("Scan meal", systemImage: "camera")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 15)
                            .padding(.vertical, 9)
                            .background(Capsule().fill(WhoopleApexTheme.ink))
                    }
                    .buttonStyle(.plain)
                }
                intakeCard
                Text("PHOTO LOGGED TODAY")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(WhoopleApexTheme.muted)
                    .padding(.horizontal, 4)
                    .padding(.top, 4)
                mealList
                Button { captureSource = .library } label: {
                    Text("Log a meal from photos")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(WhoopleApexTheme.primary(scheme))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(RoundedRectangle(cornerRadius: 18).fill(WhoopleApexTheme.card(scheme)))
                }
                .buttonStyle(.plain)
                Button { manualItems = []; showManual = true } label: {
                    Text("Log a meal by hand")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(WhoopleApexTheme.primary(scheme))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(RoundedRectangle(cornerRadius: 18).fill(WhoopleApexTheme.card(scheme)))
                }
                .buttonStyle(.plain)
                NavigationLink { FoodSettingsView() } label: {
                    Text("Food settings")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                }
                lunchQuestion
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .whoopleApexScreen()
        .foodCapture(source: $captureSource) { meal in openedMeal = meal.id }
        .navigationDestination(item: $openedMeal) { MealDetailView(mealID: $0) }
        .sheet(isPresented: $showLunchQuestion) {
            WhoopleApexQuestionHost(question: .lunchGlucose, inputs: day.questions, glucose: day.glucoseMgdl, onClose: { showLunchQuestion = false })
                .whoopleApexSheetChrome()
        }
        .sheet(isPresented: $showManual, onDismiss: saveManualMeal) {
            FoodAdjustView(items: $manualItems, table: food.table)
        }
        .whoopleApexReloadDay(day, repo: repo, food: food)
        .onAppear { food.reload() }
    }

    private var underLimit: Bool { WhoopleFoodFormat.underSugarLimit(consumed: totals.sugar) }

    private var underLimitInk: Color {
        if underLimit {
            return scheme == .dark ? Color(hex: "#4ADE80") : Color(hex: "#15803D")
        }
        return WhoopleApexTheme.coral
    }

    private var underLimitFill: Color {
        if underLimit {
            return scheme == .dark ? Color(hex: "#30D158").opacity(0.18) : WhoopleApexTheme.successSoft
        }
        return scheme == .dark ? WhoopleApexTheme.coral.opacity(0.22) : Color(hex: "#FDECEC")
    }

    private func saveManualMeal() {
        guard !manualItems.isEmpty else { return }
        let meal = Meal(date: Date(), items: manualItems)
        Task {
            if let saved = await food.log(meal, photoJPEG: nil, repo: repo) {
                openedMeal = saved.id
                await day.reload(repo: repo, food: food)
            }
        }
    }

    private var intakeCard: some View {
        WhoopleApexCard {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top) {
                    WhoopleApexTwoTone(primary: "Today's intake", secondary: "low-sugar target")
                    Spacer()
                    Text(WhoopleFoodFormat.underSugarLimit(consumed: totals.sugar) ? "Under limit" : "Over limit")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(underLimitInk)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(underLimitFill))
                }
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        WhoopleDotMatrixView(
                            text: WhoopleDotMatrix.gramsGlyph(totals.sugar),
                            color: WhoopleApexTheme.primary(scheme),
                            glow: scheme == .dark ? WhoopleApexTheme.neonAmber.opacity(0.55) : nil
                        )
                        Text("sugar today · limit 25g")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        HStack(alignment: .firstTextBaseline, spacing: 1) {
                            Text(WhoopleFoodFormat.grams(totals.carbs))
                                .font(.system(size: 28, weight: .bold))
                            Text("g")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                        }
                        .foregroundStyle(WhoopleApexTheme.primary(scheme))
                        Text("carbs · goal <100g")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                    }
                }
                HStack(spacing: 12) {
                    progressCol("Sugar", "\(WhoopleFoodFormat.grams(totals.sugar)) / 25g", WhoopleFoodFormat.progress(consumed: totals.sugar, goal: 25), WhoopleApexTheme.ink)
                    progressCol("Carbs", "\(WhoopleFoodFormat.grams(totals.carbs)) / 100g", WhoopleFoodFormat.progress(consumed: totals.carbs, goal: 100), WhoopleApexTheme.muted)
                }
            }
        }
    }

    private func progressCol(_ title: String, _ value: String, _ fraction: Double, _ fill: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title)
                Spacer()
                Text(value)
            }
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(WhoopleApexTheme.secondary(scheme))
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(scheme == .dark ? Color.white.opacity(0.12) : WhoopleApexTheme.stone)
                    Capsule().fill(scheme == .dark ? Color.white : fill)
                        .frame(width: geo.size.width * CGFloat(fraction))
                }
            }
            .frame(height: 7)
        }
    }

    @ViewBuilder private var mealList: some View {
        if WhoopleRestyleDemo.isActive {
            demoMeal("Eggs & Avocado Bowl", "8:20 AM", 12, 2, 380)
            demoMeal("Grilled Salmon Salad", "12:45 PM", 18, 4, 510)
            demoMeal("Greek Yogurt & Berries", "3:30 PM", 16, 6, 220)
        } else if meals.isEmpty {
            Text("No meals yet today. Scan a plate and carbs plus sugar land here.")
                .font(.system(size: 14))
                .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                .padding(16)
        } else {
            ForEach(meals.reversed()) { meal in
                Button { openedMeal = meal.id } label: {
                    mealRow(
                        name: meal.items.first?.name ?? meal.type.title,
                        time: meal.date.formatted(date: .omitted, time: .shortened),
                        carbs: meal.totals.carbs,
                        sugar: meal.totals.sugar,
                        kcal: meal.totals.kcal,
                        photo: food.photoURL(for: meal)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func demoMeal(_ name: String, _ time: String, _ carbs: Double, _ sugar: Double, _ kcal: Double) -> some View {
        mealRow(name: name, time: time, carbs: carbs, sugar: sugar, kcal: kcal, photo: nil)
    }

    private func mealRow(name: String, time: String, carbs: Double, sugar: Double, kcal: Double, photo: URL?) -> some View {
        WhoopleApexCard(padding: 12, radius: 22) {
            HStack(spacing: 12) {
                WhoopleFoodMealThumb()
                    .frame(width: 56, height: 56)
                    .overlay {
                        if let photo { FoodPhoto(url: photo).clipShape(RoundedRectangle(cornerRadius: 14)) }
                    }
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text(name)
                            .font(.system(size: 15.5, weight: .bold))
                            .foregroundStyle(WhoopleApexTheme.primary(scheme))
                            .lineLimit(1)
                        Spacer()
                        Text(time)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                    }
                    HStack(spacing: 7) {
                        Text(WhoopleFoodFormat.carbsBadge(carbs))
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(scheme == .dark ? Color.white : WhoopleApexTheme.ink)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(scheme == .dark ? Color.white.opacity(0.12) : WhoopleApexTheme.stone)
                            )
                        Text(WhoopleFoodFormat.sugarBadge(sugar))
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(scheme == .dark ? Color(hex: "#FF8A70") : Color.white)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(scheme == .dark ? Color(hex: "#FF5A36").opacity(0.22) : WhoopleApexTheme.ink)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(scheme == .dark ? Color(hex: "#FF5A36").opacity(0.40) : Color.clear, lineWidth: 1)
                                    )
                            )
                        Spacer()
                        Text(WhoopleFoodFormat.kcalLabel(kcal))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                    }
                }
            }
        }
    }

    private var lunchQuestion: some View {
        Button { showLunchQuestion = true } label: {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Did lunch spike")
                        .font(.system(size: 14.5, weight: .semibold))
                    Text("my glucose?")
                        .font(.system(size: 14.5, weight: .medium))
                        .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                }
                .foregroundStyle(WhoopleApexTheme.primary(scheme))
                Spacer()
                Text("+18")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(WhoopleApexTheme.primary(scheme))
                Text("mg/dL")
                    .font(.system(size: 12))
                    .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(scheme == .dark ? Color.white.opacity(0.08) : WhoopleApexTheme.stone))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .background(
                RoundedRectangle(cornerRadius: 22)
                    .fill(WhoopleApexTheme.card(scheme))
                    .overlay(RoundedRectangle(cornerRadius: 22).stroke(WhoopleApexTheme.cardBorder(scheme)))
            )
        }
        .buttonStyle(.plain)
    }
}
#endif
