#if os(iOS)
import SwiftUI
import StrandDesign
import WhoopStore

/// WHOOP Health tab (Mobbin 073): purple header, Advanced Labs, Health Monitor grid, Stress entry, Weekly Trends.
struct WhoopHealthTabView: View {
    @EnvironmentObject private var repo: Repository
    @EnvironmentObject private var model: AppModel

    @State private var day: DailyMetric?
    @State private var vitals: DailyMetric?

    private var hrv: Double? { day?.avgHrv ?? vitals?.avgHrv }
    private var rhr: Int? { day?.restingHr ?? vitals?.restingHr }
    private var resp: Double? { day?.respRateBpm ?? vitals?.respRateBpm }
    private var spo2: Double? { day?.spo2Pct ?? vitals?.spo2Pct }
    private var tempDev: Double? { day?.skinTempDevC ?? vitals?.skinTempDevC }

    @State private var stressLevel: Double?

    private var vitalItems: [WhoopleVitals.Item] {
        WhoopleVitals.items(day: day, fallback: vitals, baselines: repo.chargeBaselines)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("HEALTH")
                    .font(WhoopType.labelCaps(13))
                    .tracking(1.4)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)

                advancedLabsCard
                healthMonitorCard
                stressEntryCard

                NavigationLink(value: TabRoute.whoopTrend("recovery")) {
                    EmptyView()
                }.hidden()

                NavigationLink {
                    WhoopWeeklyTrendsView()
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("WEEKLY TRENDS")
                                .font(WhoopType.rowCaps(13))
                                .tracking(0.8)
                                .foregroundStyle(.white)
                            Text("Recovery, HRV, RHR, Strain, Sleep")
                                .font(WhoopType.caption(12))
                                .foregroundStyle(WhoopIOSDesign.textSecondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .foregroundStyle(WhoopIOSDesign.textTertiary)
                    }
                    .padding(16)
                    .background(cardBG)
                }
                .buttonStyle(.plain)

                Color.clear.frame(height: 100)
            }
            .padding(.horizontal, WhoopIOSDesign.pageMargin)
        }
        .background(healthBackground.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .toolbar(.hidden, for: .navigationBar)
        .task { await reload() }
        .onChange(of: repo.refreshSeq) { _, _ in Task { await reload() } }
    }

    private var healthBackground: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: Color(hex: "#2B2350"), location: 0),
                .init(color: Color(hex: "#1A1830"), location: 0.28),
                .init(color: WhoopIOSDesign.bgMid, location: 0.55),
                .init(color: WhoopIOSDesign.bgBottom, location: 1)
            ],
            startPoint: .top, endPoint: .bottom
        )
    }

    private var cardBG: some View {
        RoundedRectangle(cornerRadius: WhoopIOSDesign.cardRadius, style: .continuous)
            .fill(WhoopIOSDesign.card.opacity(0.95))
    }

    private var advancedLabsCard: some View {
        NavigationLink { LabBookView() } label: { advancedLabsContent }
            .buttonStyle(.plain)
    }

    private var advancedLabsContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("ADVANCED LABS")
                    .font(WhoopType.rowCaps(13))
                    .tracking(0.8)
                    .foregroundStyle(.white)
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(WhoopIOSDesign.textTertiary)
            }
            HStack(alignment: .top, spacing: 12) {
                Text("Log lab results on this device and see them next to your Whoople data.")
                    .font(WhoopType.body(14))
                    .foregroundStyle(WhoopIOSDesign.textBody)
                ZStack {
                    Circle()
                        .stroke(
                            AngularGradient(colors: [WhoopIOSDesign.recoveryGreen, WhoopIOSDesign.stressHigh, WhoopIOSDesign.strainBlue, WhoopIOSDesign.recoveryGreen], center: .center),
                            lineWidth: 6
                        )
                        .frame(width: 64, height: 64)
                    Image(systemName: "testtube.2")
                        .foregroundStyle(.white)
                }
            }
            Text("OPEN LAB BOOK →")
                .font(WhoopType.labelCaps(12))
                .tracking(0.8)
                .foregroundStyle(WhoopIOSDesign.strainBlue)
        }
        .padding(16)
        .background(cardBG)
    }

    private var healthMonitorCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("HEALTH MONITOR")
                    .font(WhoopType.rowCaps(13))
                    .tracking(0.8)
                    .foregroundStyle(.white)
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(WhoopIOSDesign.textTertiary)
            }
            HStack(spacing: 0) {
                ForEach(vitalItems) { vitalTile($0) }
            }
            let summary = WhoopleHealthRange.summarize(vitalItems.map(\.status))
            HStack(spacing: 8) {
                Image(systemName: summary.allInRange ? "checkmark.square.fill" : "exclamationmark.square.fill")
                    .foregroundStyle(summary.allInRange ? WhoopIOSDesign.recoveryGreen
                                     : (summary.label == "NO DATA" ? WhoopIOSDesign.textTertiary : WhoopIOSDesign.stressHigh))
                Text("\(summary.label.capitalized) · \(summary.detail)")
                    .font(WhoopType.caption(12))
                    .foregroundStyle(WhoopIOSDesign.textBody)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Capsule().fill(Color.black.opacity(0.35)))
        }
        .padding(16)
        .background(cardBG)
    }

    private func vitalTile(_ item: WhoopleVitals.Item) -> some View {
        let (symbol, color): (String, Color) = {
            switch item.status {
            case .inRange: return ("checkmark.square.fill", WhoopIOSDesign.recoveryGreen)
            case .high: return ("arrow.up.square.fill", WhoopIOSDesign.stressHigh)
            case .low: return ("arrow.down.square.fill", WhoopIOSDesign.stressHigh)
            case .noData: return ("minus.square", WhoopIOSDesign.textTertiary)
            }
        }()
        return VStack(spacing: 8) {
            Image(systemName: item.icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)
            Text(item.title)
                .font(WhoopType.caption(10))
                .tracking(0.6)
                .foregroundStyle(WhoopIOSDesign.textSecondary)
            Image(systemName: symbol).foregroundStyle(color).font(.system(size: 14))
            Text(item.valueText)
                .font(WhoopType.caption(11))
                .foregroundStyle(WhoopIOSDesign.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    private var stressEntryCard: some View {
        NavigationLink {
            WhoopStressMonitorView()
        } label: {
            HStack(spacing: 14) {
                WhoopStressGauge(level: stressLevel ?? 0, diameter: 72)
                VStack(alignment: .leading, spacing: 4) {
                    Text("STRESS MONITOR")
                        .font(WhoopType.rowCaps(13))
                        .tracking(0.8)
                        .foregroundStyle(.white)
                    Text(stressLevel == nil ? "No data yet today" : "\(WhoopleStress.valueText(stressLevel)) · \(WhoopleStress.label(stressLevel).capitalized)")
                        .font(WhoopType.body(15))
                        .foregroundStyle(WhoopIOSDesign.textBody)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(WhoopIOSDesign.textTertiary)
            }
            .padding(16)
            .background(cardBG)
        }
        .buttonStyle(.plain)
    }

    private func reload() async {
        day = repo.today ?? repo.days.last
        vitals = Repository.lastVitalsDay(days: repo.days) ?? day
        if let snap = await StressDayCurve.today(repo: repo) {
            stressLevel = WhoopleStress.current(hourLevels: snap.result.hours.map(\.level), dayMean: snap.result.dayMean)
        } else { stressLevel = nil }
    }
}

#endif
