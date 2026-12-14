#if os(iOS)
import SwiftUI
import StrandDesign
import WhoopStore

/// Whoople Health tab: restyle chrome with Advanced Labs + Stress in glass, monitor + trends on cream.
struct WhoopHealthTabView: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var repo: Repository
    @EnvironmentObject private var model: AppModel

    @State private var day: DailyMetric?
    @State private var vitals: DailyMetric?
    @State private var stressLevel: Double?

    private var vitalItems: [WhoopleVitals.Item] {
        WhoopleVitals.items(day: day, fallback: vitals, baselines: repo.chargeBaselines)
    }

    var body: some View {
        WhoopleRestyleTabScaffold(title: "Health", sheetMinHeight: 420) {
            VStack(spacing: 12) {
                WhoopleGlassCard { advancedLabsContent }
                WhoopleGlassCard { stressHeroContent }
            }
        } sheet: {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    healthMonitorContent
                    weeklyTrendsRow
                    Color.clear.frame(height: 90)
                }
            }
            .scrollIndicators(.hidden)
        }
        .task { await reload() }
        .onChange(of: repo.refreshSeq) { _, _ in Task { await reload() } }
    }

    private var advancedLabsContent: some View {
        NavigationLink { LabBookView() } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Advanced labs")
                        .font(WhoopType.rowCaps(13))
                        .textCase(.uppercase)
                        .foregroundStyle(.white.opacity(0.92))
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(.white.opacity(0.55))
                }
                HStack(alignment: .top, spacing: 12) {
                    Text("Log lab results on this device and see them next to your Whoople data.")
                        .font(WhoopType.body(14))
                        .foregroundStyle(.white.opacity(0.8))
                    ZStack {
                        Circle()
                            .stroke(
                                AngularGradient(
                                    colors: [
                                        WhoopleRestylePalette.ringRecovery,
                                        WhoopleRestylePalette.heroAmber,
                                        WhoopleRestylePalette.accentCyan,
                                        WhoopleRestylePalette.ringRecovery,
                                    ],
                                    center: .center
                                ),
                                lineWidth: 5
                            )
                            .frame(width: 56, height: 56)
                        Image(systemName: "testtube.2")
                            .foregroundStyle(.white)
                    }
                }
                Text("Open lab book")
                    .font(WhoopType.labelCaps(11))
                    .foregroundStyle(WhoopleRestylePalette.accentCyan)
            }
        }
        .buttonStyle(.plain)
    }

    private var stressHeroContent: some View {
        NavigationLink { WhoopStressMonitorView() } label: {
            HStack(spacing: 14) {
                WhoopStressGauge(level: stressLevel ?? 0, diameter: 64)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Stress monitor")
                        .font(WhoopType.rowCaps(13))
                        .textCase(.uppercase)
                        .foregroundStyle(.white.opacity(0.92))
                    Text(stressLine)
                        .font(WhoopType.body(14))
                        .foregroundStyle(.white.opacity(0.78))
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(.white.opacity(0.55))
            }
        }
        .buttonStyle(.plain)
    }

    private var stressLine: String {
        if stressLevel == nil { return "No data yet today" }
        return "\(WhoopleStress.valueText(stressLevel)) · \(WhoopleStress.label(stressLevel).capitalized)"
    }

    private var healthMonitorContent: some View {
        WhoopleCreamCard {
            VStack(alignment: .leading, spacing: 14) {
                Text("Health monitor")
                    .font(WhoopType.rowCaps(13))
                    .textCase(.uppercase)
                    .foregroundStyle(WhoopleRestyleCopy.caps(colorScheme))
                HStack(spacing: 0) {
                    ForEach(vitalItems) { vitalTile($0) }
                }
                let summary = WhoopleHealthRange.summarize(vitalItems.map(\.status))
                HStack(spacing: 8) {
                    Image(systemName: summary.allInRange ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                        .foregroundStyle(summary.allInRange ? WhoopleRestylePalette.ringRecovery : WhoopleRestylePalette.heroAmber)
                    Text("\(summary.label.capitalized) · \(summary.detail)")
                        .font(WhoopType.caption(12))
                        .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
                }
            }
        }
    }

    private func vitalTile(_ item: WhoopleVitals.Item) -> some View {
        let (symbol, color): (String, Color) = {
            switch item.status {
            case .inRange: return ("checkmark.square.fill", WhoopleRestylePalette.ringRecovery)
            case .high, .low: return ("arrow.up.square.fill", WhoopleRestylePalette.heroAmber)
            case .noData: return ("minus.square", WhoopleRestyleCopy.body(colorScheme))
            }
        }()
        return VStack(spacing: 8) {
            Image(systemName: item.icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(WhoopleRestyleCopy.title(colorScheme))
            Text(item.title)
                .font(WhoopType.caption(10))
                .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
            Image(systemName: symbol).foregroundStyle(color).font(.system(size: 14))
            Text(item.valueText)
                .font(WhoopType.caption(11))
                .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    private var weeklyTrendsRow: some View {
        NavigationLink { WhoopWeeklyTrendsView() } label: {
            WhoopleCreamCard {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Weekly trends")
                            .font(WhoopType.cardTitle(16))
                            .foregroundStyle(WhoopleRestyleCopy.title(colorScheme))
                        Text("Recovery, HRV, RHR, Strain, Sleep")
                            .font(WhoopType.caption(12))
                            .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
                }
            }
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