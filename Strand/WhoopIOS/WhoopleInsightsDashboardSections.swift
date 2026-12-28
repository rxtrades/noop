#if os(iOS)
import SwiftUI
import StrandAnalytics
import WhoopStore

/// Legacy home dashboards (rings, monitors, My Day, metrics, charts) restyled for the Insights tab.
struct WhoopleInsightsDashboardSections: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var repo: Repository
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var router: NavRouter
    @EnvironmentObject private var profileStore: ProfileStore

    @AppStorage(UnitPrefs.effortScaleKey) private var effortScaleRaw = EffortScale.whoop.rawValue
    @AppStorage("whoople.goal.steps") private var stepGoal = 8000

    @State private var displayDay: DailyMetric?
    @State private var vitalsDay: DailyMetric?
    @State private var scores = WhoopleDayScores.Snapshot(
        todayRow: nil,
        sleepDay: nil,
        recoveryDay: nil,
        sleepPerf: nil,
        recovery: nil,
        strain: nil,
        steps: nil,
        sleepCarriedForward: false,
        recoveryCarriedForward: false
    )
    @State private var todayWorkouts: [WorkoutRow] = []
    @State private var stressLevelValue: Double?
    @State private var stressHours: [Double?] = []
    @State private var plan: WhoopleSleepPlan?
    @State private var ringAnimationToken = 0
    @State private var insightIndex = 0

    private var effortScale: EffortScale { UnitPrefs.resolveEffortScale(effortScaleRaw) }
    private var todayKey: String { Repository.localDayKey(Repository.logicalDay(Date())) }

    private var vitalItems: [WhoopleVitals.Item] {
        WhoopleVitals.items(day: displayDay, fallback: vitalsDay, baselines: repo.chargeBaselines)
    }

    private var insightCards: [(title: String, body: String)] {
        var cards: [(String, String)] = []
        if let hrv = displayDay?.avgHrv ?? vitalsDay?.avgHrv,
           let base = repo.chargeBaselines?.hrv.baseline, base > 0 {
            let pct = Int((((hrv - base) / base) * 100).rounded())
            if abs(pct) >= 10 {
                let title = pct > 0 ? String(localized: "Elevated HRV") : String(localized: "Lower HRV")
                let body = pct > 0
                    ? String(localized: "Your HRV is \(abs(pct))% higher than usual, which signals strong recovery readiness.")
                    : String(localized: "Your HRV is \(abs(pct))% lower than usual. Ease into the day and protect sleep tonight.")
                cards.append((title, body))
            }
        }
        if let sleep = scores.sleepPerf, sleep >= 80 {
            cards.append((String(localized: "Solid sleep performance"),
                          String(localized: "Last night's sleep performance hit \(Int(sleep.rounded()))%. Keep the same bedtime window tonight.")))
        }
        return cards
    }

    private var sleepFraction: Double { (scores.sleepPerf ?? 0) / 100 }
    private var recoveryFraction: Double { (scores.recovery ?? 0) / 100 }
    private var strainFraction: Double {
        guard let strain = scores.strain else { return 0 }
        if WhoopleRestyleDemo.isActive { return WhoopleStrain.fraction(whoopScale: strain) }
        return WhoopleStrain.fraction(stored: strain)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: WhoopleRestyleLayout.cardStackSpacing) {
            WhoopleSectionHeader(title: "Today's rings")
                .padding(.top, WhoopleRestyleLayout.sectionHeaderTop)
                .id(WhoopleInsightsNavigation.ringsAnchorID)

            WhoopleCreamCard {
                HStack(alignment: .top, spacing: 8) {
                    NavigationLink { WhoopSleepDetailView() } label: { sleepRing }.buttonStyle(.plain)
                    NavigationLink { recoveryDestination } label: { recoveryRing }.buttonStyle(.plain)
                    NavigationLink { strainDestination } label: { strainRing }.buttonStyle(.plain)
                }
            }

            if !insightCards.isEmpty {
                insightStack
            }

            monitorsRow

            myDayBlock

            dashboardBlock

            if stressSparkValues.count >= 2 {
                stressChartBlock
            }

            if hasTrendSparkData {
                strainRecoveryChartBlock
            }
        }
        .task(id: repo.refreshSeq) {
            await load()
            ringAnimationToken += 1
        }
    }

    // MARK: - Rings

    private var sleepRing: some View {
        let perf = scores.sleepPerf
        let has = perf != nil
        return WhoopleRestyleRingColumn(
            label: "Sleep",
            fraction: has ? (perf! / 100) : 0,
            displayValue: perf ?? 0,
            format: { has ? "\(Int($0.rounded()))" : WhoopleRestyleCopy.noData },
            accent: WhoopleRestylePalette.ringSleep,
            valueSuffix: has ? "%" : nil,
            animationToken: ringAnimationToken
        )
    }

    private var recoveryRing: some View {
        let rec = scores.recovery
        let has = rec != nil
        return WhoopleRestyleRingColumn(
            label: "Recovery",
            fraction: has ? (rec! / 100) : 0,
            displayValue: rec ?? 0,
            format: { has ? "\(Int($0.rounded()))" : WhoopleRestyleCopy.noData },
            accent: WhoopleRestylePalette.ringRecovery,
            valueSuffix: has ? "%" : nil,
            animationToken: ringAnimationToken
        )
    }

    private var strainRing: some View {
        let strain = scores.strain
        let has = strain != nil
        return WhoopleRestyleRingColumn(
            label: "Strain",
            fraction: has ? strainFraction : 0,
            displayValue: strain ?? 0,
            format: { has ? UnitFormatter.effortDisplay($0, scale: effortScale) : WhoopleRestyleCopy.noData },
            accent: WhoopleRestylePalette.ringStrain,
            animationToken: ringAnimationToken
        )
    }

    private var recoveryDestination: some View { WhoopRecoveryDetailView() }
    private var strainDestination: some View { WhoopStrainDetailView() }

    private var stepsAverage: Int? {
        let v = repo.days.suffix(14).compactMap(\.steps)
        return v.count >= 3 ? v.reduce(0, +) / v.count : nil
    }

    // MARK: - Insight

    private var insightStack: some View {
        let cards = insightCards
        let idx = min(max(insightIndex, 0), max(cards.count - 1, 0))
        let current = cards[idx]
        return WhoopleCreamCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top) {
                    Text(current.0)
                        .font(WhoopType.cardTitle(16))
                        .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                    Spacer(minLength: 8)
                    if cards.count > 1 {
                        Button { insightIndex = (idx + 1) % cards.count } label: {
                            Text("\(idx + 1)/\(cards.count)")
                                .font(WhoopType.caption(11))
                                .monospacedDigit()
                                .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                        }
                        .buttonStyle(.plain)
                    }
                }
                Text(current.1)
                    .font(WhoopType.body(14))
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Monitors

    private var monitorsRow: some View {
        VStack(alignment: .leading, spacing: WhoopleRestyleLayout.cardStackSpacing) {
            WhoopleSectionHeader(title: "Monitors")
                .padding(.top, WhoopleRestyleLayout.sectionHeaderTop)
            HStack(alignment: .top, spacing: WhoopleRestyleLayout.cardStackSpacing) {
                NavigationLink(value: TabRoute.health) {
                    monitorCard(title: "Health", detail: healthMonitorLine)
                }
                .buttonStyle(.plain)
                NavigationLink(value: TabRoute.stress) {
                    monitorCard(title: "Stress", detail: stressMonitorLine)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func monitorCard(title: String, detail: String) -> some View {
        WhoopleCreamCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(title)
                        .font(WhoopType.cardTitle(15))
                        .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                }
                Text(detail)
                    .font(WhoopType.caption(12))
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var healthMonitorLine: String {
        let s = WhoopleHealthRange.summarize(vitalItems.map(\.status))
        return s.detail.isEmpty ? s.label : "\(s.label.capitalized). \(s.detail)"
    }

    private var stressMonitorLine: String {
        guard stressLevelValue != nil else { return "No stress data yet today." }
        return "\(WhoopleStress.valueText(stressLevelValue)) · \(WhoopleStress.label(stressLevelValue))"
    }

    // MARK: - My Day

    @ViewBuilder private var myDayBlock: some View {
        let sleepPlan = plan ?? WhoopleSleepPlanProvider.plan(repo: repo)
        let hasActivities = !todayWorkouts.isEmpty || (displayDay?.totalSleepMin ?? 0) > 0
        WhoopleSectionHeader(title: "My day")
            .padding(.top, WhoopleRestyleLayout.sectionHeaderTop)
        NavigationLink(value: TabRoute.sleep) {
            WhoopleCreamCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Tonight's sleep")
                        .font(WhoopType.cardTitle(16))
                        .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                    HStack {
                        Text(WhoopleSleepPlanner.clockLabel(minutes: sleepPlan.targetBedtimeMin))
                            .font(WhoopType.metric(22))
                            .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                            .monospacedDigit()
                        Spacer()
                        Text(WhoopleSleepPlanner.durationLabel(minutes: sleepPlan.needMin))
                            .font(WhoopType.caption(12))
                            .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                    }
                    if sleepPlan.isDebt {
                        Text("\(WhoopleSleepPlanner.durationLabel(minutes: sleepPlan.debtMin)) sleep debt added to tonight's need")
                            .font(WhoopType.caption(11))
                            .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                    }
                }
            }
        }
        .buttonStyle(.plain)

        if hasActivities {
            WhoopleCreamCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Activities")
                        .font(WhoopType.cardTitle(16))
                        .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                    if let sleepMins = displayDay?.totalSleepMin, sleepMins > 0 {
                        Text("Sleep \(formatDuration(sleepMins))")
                            .font(WhoopType.body(14))
                            .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                    }
                    ForEach(Array(todayWorkouts.prefix(3)), id: \.startTs) { w in
                        NavigationLink(destination: WhoopWorkoutDetailView(workout: w)) {
                            HStack {
                                Text(w.sport)
                                    .font(WhoopType.body(14))
                                    .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        } else {
            WhoopleCreamCard {
                Text("No activities yet today.")
                    .font(WhoopType.body(14))
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
            }
        }

        Button { router.requestQuickActions() } label: {
            Text("ADD TO MY DAY")
                .font(WhoopType.labelCaps(11))
                .tracking(0.8)
                .foregroundStyle(WhoopleRestylePalette.ink)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Capsule().fill(Color.white))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Dashboard

    private var dashboardBlock: some View {
        VStack(alignment: .leading, spacing: WhoopleRestyleLayout.cardStackSpacing) {
            HStack {
                WhoopleSectionHeader(title: "My dashboard")
                Spacer()
                NavigationLink { WhoopDashboardView() } label: {
                    Text("CUSTOMIZE")
                        .font(WhoopType.labelCaps(11))
                        .tracking(0.8)
                        .foregroundStyle(WhoopleRestylePalette.accentCyan)
                }
                .buttonStyle(.plain)
            }
            .padding(.top, WhoopleRestyleLayout.sectionHeaderTop)

            ForEach(dashboardRows) { row in
                NavigationLink(value: TabRoute.whoopTrend(row.metricKey)) {
                    WhoopleDashboardMetricRow(
                        icon: row.icon,
                        title: row.title,
                        value: row.value,
                        baseline: row.baseline,
                        trend: row.trend
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private struct DashRow: Identifiable {
        let id: String
        let metricKey: String
        let icon: String
        let title: String
        let value: String
        let baseline: String?
        let trend: WhoopTrendDirection
    }

    private var dashboardRows: [DashRow] {
        let day = displayDay
        let hrv = day?.avgHrv ?? vitalsDay?.avgHrv
        let hrvBase = repo.chargeBaselines?.hrv.baseline
        let rhr = day?.restingHr ?? vitalsDay?.restingHr
        let rhrBase = repo.chargeBaselines.map { Int($0.restingHR.baseline.rounded()) }
        let steps = day?.steps
        let kcal = day?.activeKcalEst
        let kcalVals = repo.days.suffix(14).compactMap(\.activeKcalEst)
        let kcalAvg: Double? = kcalVals.count >= 3 ? kcalVals.reduce(0, +) / Double(kcalVals.count) : nil

        func trend(current: Double?, baseline: Double?, higherIsBetter: Bool) -> WhoopTrendDirection {
            guard let current, let baseline, baseline > 0 else { return .flat }
            let delta = current - baseline
            if abs(delta / baseline) < 0.03 { return .flat }
            let up = delta > 0
            if higherIsBetter { return up ? .upGood : .downBad }
            return up ? .upBad : .downGood
        }

        return [
            DashRow(id: "rhr", metricKey: "rhr", icon: "heart.fill", title: "RESTING HEART RATE",
                    value: rhr.map { "\($0) bpm" } ?? WhoopleRestyleCopy.noData,
                    baseline: rhrBase.map { "Baseline \($0) bpm" },
                    trend: trend(current: rhr.map(Double.init), baseline: rhrBase.map(Double.init), higherIsBetter: false)),
            DashRow(id: "steps", metricKey: "steps", icon: "figure.walk", title: "STEPS",
                    value: steps.map { Self.intFormatter.string(from: NSNumber(value: $0)) ?? "\($0)" } ?? WhoopleRestyleCopy.noData,
                    baseline: "Goal \(Self.intFormatter.string(from: NSNumber(value: stepGoal)) ?? "\(stepGoal)")",
                    trend: trend(current: steps.map(Double.init), baseline: Double(stepGoal), higherIsBetter: true)),
            DashRow(id: "hrv", metricKey: "hrv", icon: "waveform.path.ecg", title: "HEART RATE VARIABILITY",
                    value: hrv.map { "\(Int($0.rounded())) ms" } ?? WhoopleRestyleCopy.noData,
                    baseline: hrvBase.map { "Baseline \(Int($0.rounded())) ms" },
                    trend: trend(current: hrv, baseline: hrvBase, higherIsBetter: true)),
            DashRow(id: "kcal", metricKey: "energy_kcal", icon: "flame.fill", title: "CALORIES",
                    value: kcal.map { Self.intFormatter.string(from: NSNumber(value: Int($0.rounded()))) ?? "\(Int($0))" } ?? WhoopleRestyleCopy.noData,
                    baseline: kcalAvg.map { "14-day avg \(Self.intFormatter.string(from: NSNumber(value: Int($0.rounded()))) ?? "\(Int($0))")" },
                    trend: trend(current: kcal, baseline: kcalAvg, higherIsBetter: true)),
        ]
    }

    private static let intFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        return f
    }()

    // MARK: - Charts

    private var stressChartBlock: some View {
        NavigationLink(value: TabRoute.stress) {
            WhoopleCreamCard {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Stress today")
                        .font(WhoopType.cardTitle(16))
                        .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                    WhoopSparkline(
                        values: stressSparkValues,
                        tint: WhoopleRestylePalette.accentCyan,
                        fill: WhoopleRestylePalette.accentCyan.opacity(0.12)
                    )
                    .frame(height: 72)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var strainRecoveryChartBlock: some View {
        WhoopleCreamCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Strain and recovery")
                    .font(WhoopType.cardTitle(16))
                    .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                HStack(spacing: 16) {
                    legendDot(WhoopleRestylePalette.ringStrain, "Strain")
                    legendDot(WhoopleRestylePalette.ringRecovery, "Recovery")
                }
                WhoopDualSparkline(
                    primary: strainSparkValues,
                    secondary: recoverySparkValues,
                    primaryTint: WhoopleRestylePalette.ringStrain,
                    secondaryTint: WhoopleRestylePalette.ringRecovery
                )
                .frame(height: 88)
            }
        }
    }

    private func legendDot(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(title)
                .font(WhoopType.caption(11))
                .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
        }
    }

    private var stressSparkValues: [Double] { stressHours.compactMap { $0 } }

    private var strainSparkValues: [Double] {
        repo.days.suffix(14).map { WhoopleStrain.fraction(stored: $0.strain) }
    }

    private var recoverySparkValues: [Double] {
        repo.days.suffix(14).map { ($0.recovery ?? 0) / 100 }
    }

    private var hasTrendSparkData: Bool {
        repo.days.suffix(14).contains { $0.strain != nil || $0.recovery != nil }
    }

    private func formatDuration(_ minutes: Double) -> String {
        let h = Int(minutes) / 60
        let m = Int(minutes) % 60
        return String(format: "%d:%02d", h, m)
    }

    private func load() async {
        let selectedDayKey = todayKey
        let restByDay = await WhoopleDayScores.sleepPerformanceByDay(repo: repo)
        scores = WhoopleDayScores.resolve(
            days: repo.days,
            today: repo.today,
            todayKey: selectedDayKey,
            demo: WhoopleRestyleDemo.dayScoreDemo,
            sleepPerformanceByDay: restByDay
        )
        displayDay = scores.todayRow
            ?? repo.days.first(where: { $0.day == selectedDayKey })
            ?? repo.today
        vitalsDay = Repository.lastVitalsDay(days: repo.days, todayKey: selectedDayKey)
        insightIndex = 0

        let rows = await repo.workoutRows(days: 14)
        let start = Calendar.current.startOfDay(for: Repository.logicalDay(Date()))
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start) ?? start
        let startTs = Int(start.timeIntervalSince1970)
        let endTs = Int(end.timeIntervalSince1970)
        todayWorkouts = rows
            .filter { $0.startTs >= startTs && $0.startTs < endTs }
            .sorted { $0.startTs > $1.startTs }

        plan = WhoopleSleepPlanProvider.plan(repo: repo)
        if let snap = await StressDayCurve.today(repo: repo) {
            let levels = snap.result.hours.map(\.level)
            stressHours = levels
            stressLevelValue = WhoopleStress.current(hourLevels: levels, dayMean: snap.result.dayMean)
        } else {
            stressHours = []
            stressLevelValue = nil
        }
    }
}

struct WhoopleDashboardMetricRow: View {
    @Environment(\.colorScheme) private var colorScheme
    var icon: String
    var title: String
    var value: String
    var baseline: String?
    var trend: WhoopTrendDirection

    var body: some View {
        WhoopleCreamCard {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                    .frame(width: 28, height: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(WhoopType.rowCaps(12))
                        .tracking(WhoopType.rowTracking)
                        .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                    if let baseline {
                        Text(baseline)
                            .font(WhoopType.caption(12))
                            .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                    }
                }
                Spacer(minLength: 8)
                HStack(spacing: 6) {
                    Text(value)
                        .font(WhoopType.metric(17))
                        .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                        .monospacedDigit()
                    Image(systemName: trend.systemImage)
                        .font(.system(size: trend == .flat ? 5 : 11, weight: .bold))
                        .foregroundStyle(whoopleTrendTint(trend))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                }
            }
        }
    }

    private func whoopleTrendTint(_ trend: WhoopTrendDirection) -> Color {
        switch trend {
        case .upGood, .downGood: return WhoopleRestylePalette.accentCyan
        case .upBad, .downBad: return WhoopleRestylePalette.heroAmber
        case .flat: return WhoopleRestylePalette.secondaryText(colorScheme)
        }
    }
}
#endif