#if os(iOS)
import SwiftUI
import StrandDesign
import StrandAnalytics
import WhoopStore

/// Restyled recovery detail: cream sheet, tick gauge, vitals rows, contributors, Coach.
struct WhoopRecoveryDetailView: View {
    var recovery: Double? = nil
    var hrv: Double? = nil
    var rhr: Int? = nil
    var respRate: Double? = nil
    var sleepPerf: Double? = nil
    var hrvBaseline: Double? = nil
    var rhrBaseline: Int? = nil
    var respBaseline: Double? = nil
    var sleepBaseline: Double? = nil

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

    private var vitalsRow: DailyMetric? { scores.recoveryDay ?? scores.sleepDay }
    private var effectiveRecovery: Double? { recovery ?? scores.recovery }
    private var effectiveSleepPerf: Double? {
        sleepPerf ?? scores.sleepPerf
    }
    private var effectiveHrv: Double? { hrv ?? vitalsRow?.avgHrv }
    private var effectiveRhr: Int? { rhr ?? vitalsRow?.restingHr }
    private var effectiveResp: Double? { respRate ?? vitalsRow?.respRateBpm }

    private var hrvBase: Double? { hrvBaseline ?? repo.chargeBaselines?.hrv.baseline }
    private var rhrBase: Int? { rhrBaseline ?? repo.chargeBaselines.map { Int($0.restingHR.baseline.rounded()) } }
    private var respBase: Double? { respBaseline ?? repo.chargeBaselines?.resp.baseline }

    private var score: Double { effectiveRecovery ?? 0 }
    private var fraction: Double { min(max(score / 100, 0), 1) }
    private var isCalibrating: Bool { effectiveRecovery == nil }
    private var accent: Color {
        isCalibrating
            ? WhoopleRestylePalette.secondaryText(colorScheme).opacity(0.4)
            : WhoopleRestylePalette.ringRecovery
    }

    private var contextLine: String {
        if scores.recoveryCarriedForward {
            return "RECOVERY · LAST NIGHT"
        }
        return "RECOVERY · TODAY"
    }

    var body: some View {
        WhoopleDetailScaffold(
            contextLine: contextLine,
            editorialLine: editorialLine
        ) {
            WhoopleTickGauge(
                fraction: isCalibrating ? 0 : fraction,
                valueText: isCalibrating ? WhoopleRestyleCopy.noData : "\(Int(score.rounded()))",
                label: "Recovery",
                accent: accent
            )
            .id(ringToken)
        } content: {
            if isCalibrating {
                WhoopleCreamCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Calibration in progress")
                            .font(WhoopType.cardTitle())
                            .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                        Text("Wear \(WhoopleBranding.displayName) to sleep for a few more nights to unlock recovery drivers.")
                            .font(WhoopType.body(14))
                            .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                    }
                }
            }

            WhoopleDetailMetricsCard {
                WhoopleDetailMetricTrendRow(
                    icon: "waveform.path.ecg",
                    label: "Heart Rate Variability",
                    value: effectiveHrv.map { String(format: "%.0f", $0) } ?? WhoopleRestyleCopy.noData,
                    current: effectiveHrv,
                    baseline: hrvBase,
                    higherIsBetter: true
                )
                divider
                WhoopleDetailMetricTrendRow(
                    icon: "heart.fill",
                    label: "Resting Heart Rate",
                    value: effectiveRhr.map { "\($0)" } ?? WhoopleRestyleCopy.noData,
                    current: effectiveRhr.map(Double.init),
                    baseline: rhrBase.map(Double.init),
                    higherIsBetter: false
                )
                divider
                WhoopleDetailMetricTrendRow(
                    icon: "lungs.fill",
                    label: "Respiratory Rate",
                    value: effectiveResp.map { String(format: "%.1f", $0) } ?? WhoopleRestyleCopy.noData,
                    current: effectiveResp,
                    baseline: respBase,
                    higherIsBetter: false
                )
                divider
                WhoopleDetailMetricTrendRow(
                    icon: "moon.fill",
                    label: "Sleep Performance",
                    value: effectiveSleepPerf.map { "\(Int($0.rounded()))%" } ?? WhoopleRestyleCopy.noData,
                    current: effectiveSleepPerf,
                    baseline: sleepBaseline,
                    higherIsBetter: true
                )
                WhoopleDetailVsBaselineLegend()
                    .padding(.bottom, 10)
            }

            WhoopleDetailContributorsCard(title: "What's driving it", items: [
                .vsBaseline(name: "Heart rate variability", value: effectiveHrv, baseline: hrvBase, higherIsBetter: true,
                            format: { String(format: "%.0f", $0) }, unit: " ms"),
                .vsBaseline(name: "Resting heart rate", value: effectiveRhr.map(Double.init), baseline: rhrBase.map(Double.init),
                            higherIsBetter: false, format: { String(format: "%.0f", $0) }, unit: " bpm"),
                .vsBaseline(name: "Respiratory rate", value: effectiveResp, baseline: respBase, higherIsBetter: false,
                            format: { String(format: "%.1f", $0) }, unit: " rpm"),
                .vsBaseline(name: "Sleep performance", value: effectiveSleepPerf, baseline: sleepBaseline, higherIsBetter: true,
                            format: { String(format: "%.0f", $0) }, unit: "%"),
            ])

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
        guard let effectiveRecovery else {
            return String(localized: "Still calibrating. Keep wearing \(WhoopleBranding.displayName) overnight.")
        }
        if effectiveRecovery >= 67 {
            return String(localized: "Recovery looks resilient. A purposeful strain day is on the table if sleep holds tonight.")
        }
        if effectiveRecovery >= 34 {
            return String(localized: "Recovery is moderate. Train inside today's strain budget and protect bedtime.")
        }
        return String(localized: "Recovery needs rest. Keep strain light and lock in sleep consistency tonight.")
    }

    private var coachMessage: String {
        editorialLine ?? String(localized: "Ask Coach how to pace strain against recovery.")
    }

    private var divider: some View {
        Rectangle()
            .fill(WhoopleRestylePalette.secondaryText(colorScheme).opacity(0.15))
            .frame(height: 0.5)
            .padding(.leading, 44)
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