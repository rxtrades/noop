#if os(iOS)
import SwiftUI
import StrandDesign
import WhoopStore

/// Restyled strain detail: cream sheet hero gauge + zone/steps rows + Coach.
struct WhoopStrainDetailView: View {
    var strain: Double? = nil
    var steps: Int? = nil
    var hrZoneMinutes: Int? = nil
    var hrZone45Minutes: Int? = nil
    var strengthMinutes: Int? = nil
    var zone13BaselineMin: Int? = nil
    var zone45BaselineMin: Int? = nil
    var strengthBaselineMin: Int? = nil
    var stepsBaseline: Int? = nil

    @EnvironmentObject private var repo: Repository
    @EnvironmentObject private var router: NavRouter
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(UnitPrefs.effortScaleKey) private var effortScaleRaw = EffortScale.whoop.rawValue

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

    private var effortScale: EffortScale { UnitPrefs.resolveEffortScale(effortScaleRaw) }
    private var effectiveStrain: Double? { strain ?? scores.strain }
    private var effectiveSteps: Int? { steps ?? scores.steps }
    private var value: Double { effectiveStrain ?? 0 }
    private var fraction: Double { WhoopleStrain.fraction(stored: effectiveStrain) }

    private var stepsAverage: Int? {
        if let stepsBaseline { return stepsBaseline }
        let v = repo.days.suffix(14).compactMap(\.steps)
        return v.count >= 3 ? v.reduce(0, +) / v.count : nil
    }

    var body: some View {
        WhoopleDetailScaffold(
            contextLine: "STRAIN · TODAY",
            editorialLine: editorialLine
        ) {
            WhoopleTickGauge(
                fraction: fraction,
                valueText: effectiveStrain.map { UnitFormatter.effortDisplay($0, scale: effortScale) } ?? WhoopleRestyleCopy.noData,
                label: "Strain",
                accent: WhoopleRestylePalette.ringStrain
            )
            .id(ringToken)
        } content: {
            WhoopleDetailMetricsCard {
                WhoopleDetailMetricTrendRow(
                    icon: "heart.text.square",
                    label: "Heart Rate Zones 1–3",
                    value: hrZoneMinutes.map { formatDuration($0) } ?? "0:00",
                    current: hrZoneMinutes.map(Double.init),
                    baseline: zone13BaselineMin.map(Double.init),
                    higherIsBetter: true
                )
                strainDivider
                WhoopleDetailMetricTrendRow(
                    icon: "heart.fill",
                    label: "Heart Rate Zones 4–5",
                    value: hrZone45Minutes.map { formatDuration($0) } ?? "0:00",
                    current: hrZone45Minutes.map(Double.init),
                    baseline: zone45BaselineMin.map(Double.init),
                    higherIsBetter: true
                )
                strainDivider
                WhoopleDetailMetricTrendRow(
                    icon: "dumbbell.fill",
                    label: "Strength Activity Time",
                    value: strengthMinutes.map { formatDuration($0) } ?? "0:00",
                    current: strengthMinutes.map(Double.init),
                    baseline: strengthBaselineMin.map(Double.init),
                    higherIsBetter: true
                )
                strainDivider
                WhoopleDetailMetricTrendRow(
                    icon: "figure.walk",
                    label: "Steps",
                    value: effectiveSteps.map { formatSteps($0) } ?? WhoopleRestyleCopy.noData,
                    current: effectiveSteps.map(Double.init),
                    baseline: stepsAverage.map(Double.init),
                    higherIsBetter: true
                )
                WhoopleDetailVsBaselineLegend()
                    .padding(.bottom, 10)
            }

            WhoopleDetailCoachCard(message: coachMessage) {
                router.openCoach()
            }
        }
        .task(id: repo.refreshSeq) {
            await reload()
            ringToken += 1
        }
    }

    private var editorialLine: String? {
        if effectiveStrain != nil {
            if fraction < 0.45 {
                return String(localized: "Strain is building steadily. A moderate session could land you closer to today's target range.")
            }
            if fraction < 0.75 {
                return String(localized: "Strain is in a productive band. Fuel well and leave room for recovery tonight.")
            }
            return String(localized: "High strain today. Prioritize wind-down and sleep to lock in adaptation.")
        }
        return String(localized: "Start an activity to begin accumulating strain for today.")
    }

    private var coachMessage: String {
        editorialLine ?? String(localized: "Ask Coach how to balance strain and recovery.")
    }

    private var strainDivider: some View {
        Rectangle()
            .fill(WhoopleRestylePalette.secondaryText(colorScheme).opacity(0.15))
            .frame(height: 0.5)
            .padding(.leading, 44)
    }

    private func formatDuration(_ minutes: Int) -> String {
        let h = minutes / 60
        let m = minutes % 60
        return String(format: "%d:%02d", h, m)
    }

    private func formatSteps(_ n: Int) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        return f.string(from: NSNumber(value: n)) ?? "\(n)"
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