#if os(iOS)
import SwiftUI
import StrandDesign
import StrandAnalytics
import WhoopStore

/// Restyled Sleep Performance detail (Whoople cream sheet + tick gauge).
struct WhoopSleepDetailView: View {
    @EnvironmentObject private var repo: Repository
    @EnvironmentObject private var router: NavRouter
    @Environment(\.colorScheme) private var colorScheme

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
    @State private var ringToken = 0

    private var day: DailyMetric? { scores.sleepDay }
    private var sleepPerf: Double? { scores.sleepPerf }
    private var fraction: Double { (sleepPerf ?? 0) / 100 }
    private var band: Int {
        guard let sleepPerf else { return -1 }
        if sleepPerf >= 85 { return 2 }
        if sleepPerf >= 70 { return 1 }
        return 0
    }

    private var contextLine: String {
        if scores.sleepCarriedForward {
            return "SLEEP · LAST NIGHT"
        }
        return "SLEEP · TODAY"
    }

    var body: some View {
        WhoopleDetailScaffold(
            contextLine: contextLine,
            editorialLine: editorialLine,
            deltaPill: weekDeltaPill
        ) {
            WhoopleTickGauge(
                fraction: fraction,
                valueText: sleepPerf.map { "\(Int($0.rounded()))" } ?? WhoopleRestyleCopy.noData,
                label: "Sleep performance",
                accent: WhoopleRestylePalette.ringSleep
            )
            .id(ringToken)
        } content: {
            statTiles
            metricsCard
            lastNightSection
            WhoopleDetailContributorsCard(title: "What shaped your sleep", items: contributors)
            WhoopleDetailCoachCard(message: coachMessage) {
                router.openCoach()
            }
        }
        .task(id: repo.refreshSeq) {
            await reload()
            ringToken += 1
        }
    }

    private var statTiles: some View {
        HStack(spacing: 12) {
            WhoopleStatTile(
                title: "Hours vs needed",
                value: hoursVsNeeded.map { "\(Int($0.rounded()))%" } ?? WhoopleRestyleCopy.noData
            )
            WhoopleStatTile(
                title: "Sleep efficiency",
                value: efficiency.map { "\(Int($0.rounded()))%" } ?? WhoopleRestyleCopy.noData
            )
        }
    }

    private var metricsCard: some View {
        WhoopleDetailMetricsCard {
            WhoopleDetailSleepBarRow(
                icon: "moon.fill",
                label: "HOURS VS. NEEDED",
                percent: hoursVsNeeded,
                band: bandFor(hoursVsNeeded)
            )
            divider
            WhoopleDetailSleepBarRow(
                icon: "arrow.triangle.2.circlepath",
                label: "SLEEP CONSISTENCY",
                percent: consistency,
                band: bandFor(consistency)
            )
            divider
            WhoopleDetailSleepBarRow(
                icon: "bed.double.fill",
                label: "SLEEP EFFICIENCY",
                percent: efficiency,
                band: bandFor(efficiency)
            )
            HStack(spacing: 14) {
                legendSwatch(Color(hex: "#D4835C"), "Poor")
                legendSwatch(WhoopleRestylePalette.secondaryText(colorScheme).opacity(0.45), "Sufficient")
                legendSwatch(WhoopleRestylePalette.ringStrain, "Optimal")
            }
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
        }
    }

    private var lastNightSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Last Night's Sleep")
                    .font(WhoopType.title(20))
                    .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                Spacer()
                Button { router.openAlarms() } label: {
                    HStack(spacing: 4) {
                        Text("EDIT")
                            .font(WhoopType.labelCaps(11))
                            .tracking(0.8)
                        Image(systemName: "pencil")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                }
                .buttonStyle(.plain)
            }

            WhoopleCreamCard {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("ASLEEP")
                            .font(WhoopType.caption())
                            .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                        Spacer()
                        Text(asleepLabel)
                            .font(WhoopType.metric(22))
                            .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                            .monospacedDigit()
                    }

                    WhoopleDetailHypnogram(
                        deepMin: day?.deepMin ?? 0,
                        remMin: day?.remMin ?? 0,
                        lightMin: day?.lightMin ?? 0,
                        awakeMin: 0
                    )

                    if let efficiency {
                        WhoopleDetailEfficiencyBar(efficiency: efficiency)
                    }
                    if let d = day?.disturbances {
                        Text("\(d) disturbance\(d == 1 ? "" : "s") logged")
                            .font(WhoopType.caption(12))
                            .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                    }
                }
            }
        }
    }

    private var asleepLabel: String {
        guard let mins = day?.totalSleepMin else { return WhoopleRestyleCopy.noData }
        return String(format: "%d:%02d", Int(mins) / 60, Int(mins) % 60)
    }

    private var needMinutes: Double { Double(WindDownNudge.sleepNeedMinutes) }

    private var hoursVsNeeded: Double? {
        guard let asleep = day?.totalSleepMin, needMinutes > 0 else { return nil }
        return min(100, asleep / needMinutes * 100)
    }

    private var consistency: Double? {
        let recent = repo.days.suffix(7).compactMap(\.totalSleepMin).filter { $0 > 0 }
        guard recent.count >= 3 else { return nil }
        let mean = recent.reduce(0, +) / Double(recent.count)
        let varSum = recent.map { pow($0 - mean, 2) }.reduce(0, +) / Double(recent.count)
        return max(0, min(100, (1 - sqrt(varSum) / max(mean, 1)) * 100))
    }

    private var efficiency: Double? {
        WhoopleSleepPlanner.normalizedEfficiency([day?.efficiency]).map { $0 * 100 }
    }

    private var weekDeltaPill: String? {
        guard let sleepPerf else { return nil }
        let prior = repo.days.suffix(8).dropLast().compactMap { AnalyticsEngine.Rest.composite(daily: $0) }
        guard prior.count >= 3 else { return nil }
        let mean = prior.reduce(0, +) / Double(prior.count)
        let delta = sleepPerf - mean
        let sign = delta >= 0 ? "+" : ""
        return String(format: "%@%.1f vs. recent nights", sign, delta)
    }

    private var editorialLine: String? {
        guard let sleepPerf else {
            return String(localized: "Wear \(WhoopleBranding.displayName) overnight to unlock Sleep Performance.")
        }
        if sleepPerf >= 85 {
            return String(localized: "Last night delivered strong sleep performance. Keep the same bedtime window tonight.")
        }
        if sleepPerf >= 70 {
            return String(localized: "Sleep was solid. A slightly earlier wind-down could push Hours vs Needed into Optimal.")
        }
        return String(localized: "Sleep landed short of need. Protect tonight's bedtime and ease late strain.")
    }

    private var contributors: [WhoopContributor] {
        let prior = repo.days.dropLast().suffix(14)
        func avg(_ f: (DailyMetric) -> Double?) -> Double? {
            let v = prior.compactMap(f).filter { $0 > 0 }
            return v.isEmpty ? nil : v.reduce(0, +) / Double(v.count)
        }
        let restorative = day.flatMap { d -> Double? in
            guard let deep = d.deepMin, let rem = d.remMin else { return nil }
            return deep + rem
        }
        let dist = day?.disturbances.map(Double.init)
        func hm(_ m: Double) -> String { WhoopleSleepPlanner.durationLabel(minutes: m) }
        var list: [WhoopContributor] = []
        if let asleep = day?.totalSleepMin {
            list.append(.init(name: "Hours vs needed", valueText: hm(asleep), detail: "Need \(hm(needMinutes))",
                              score: WhoopleContributors.score(value: asleep, baseline: needMinutes, higherIsBetter: true)))
        } else {
            list.append(.init(name: "Hours vs needed", valueText: WhoopleRestyleCopy.noData, detail: "No sleep recorded", score: nil))
        }
        list.append(.init(name: "Consistency", valueText: consistency.map { "\(Int($0.rounded()))%" } ?? WhoopleRestyleCopy.noData,
                          detail: consistency == nil ? "Needs 3 nights" : "Last 7 nights",
                          score: consistency.map { $0 / 100 }))
        list.append(.init(name: "Efficiency", valueText: efficiency.map { "\(Int($0.rounded()))%" } ?? WhoopleRestyleCopy.noData,
                          detail: efficiency == nil ? "Not reported by this source" : "Target 90%",
                          score: efficiency.map { WhoopleContributors.score(value: $0, baseline: 90, higherIsBetter: true) }))
        list.append(.vsBaseline(name: "Deep + REM", value: restorative, baseline: avg { d in
            guard let a = d.deepMin, let b = d.remMin else { return nil }; return a + b },
                                higherIsBetter: true, format: { WhoopleSleepPlanner.durationLabel(minutes: $0) }))
        list.append(.vsBaseline(name: "Disturbances", value: dist, baseline: avg { $0.disturbances.map(Double.init) },
                                higherIsBetter: false, format: { String(format: "%.0f", $0) }))
        return list
    }

    private func bandFor(_ pct: Double?) -> Int {
        guard let pct else { return -1 }
        if pct >= 85 { return 2 }
        if pct >= 70 { return 1 }
        return 0
    }

    private var coachMessage: String {
        editorialLine ?? String(localized: "Ask Coach how to tighten your sleep routine.")
    }

    private var divider: some View {
        Rectangle()
            .fill(WhoopleRestylePalette.secondaryText(colorScheme).opacity(0.15))
            .frame(height: 0.5)
            .padding(.leading, 44)
    }

    private func legendSwatch(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 4) {
            Capsule().fill(color).frame(width: 14, height: 3)
            Text(title)
                .font(WhoopType.caption(10))
                .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
        }
    }

    private func reload() async {
        await repo.refresh()
        let key = Repository.localDayKey(Repository.logicalDay(Date()))
        let restByDay = await WhoopleDayScores.sleepPerformanceByDay(repo: repo)
        scores = WhoopleDayScores.resolve(
            days: repo.days,
            today: repo.today,
            todayKey: key,
            demo: WhoopleRestyleDemo.dayScoreDemo,
            sleepPerformanceByDay: restByDay
        )
    }
}

#endif