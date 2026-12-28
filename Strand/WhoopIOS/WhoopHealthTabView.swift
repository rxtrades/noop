#if os(iOS)
import SwiftUI
import StrandDesign
import WhoopStore

/// Whoople Health tab: restyle chrome with vitals in glass hero, labs and trends on cream.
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
        WhoopleRestyleTabScaffold(title: "Health", strongTabBarMask: true, usesStackedHeroSheet: true) {
            NavigationLink {
                WhoopleHealthMetricsView()
            } label: {
                WhoopleGlassCard {
                    healthMonitorHero
                }
            }
            .buttonStyle(.plain)
        } sheet: {
            VStack(alignment: .leading, spacing: WhoopleRestyleLayout.cardStackSpacing) {
                WhoopleCreamCard { advancedLabsContent }
                WhoopleCreamCard { stressHeroContent }
                weeklyTrendsRow
            }
        }
        .task { await reload() }
        .onChange(of: repo.refreshSeq) { _, _ in Task { await reload() } }
    }

    private var healthMonitorHero: some View {
        VStack(alignment: .leading, spacing: WhoopleRestyleLayout.cardStackSpacing) {
            Text("Health monitor")
                .font(WhoopType.rowCaps(13))
                .textCase(.uppercase)
                .foregroundStyle(.white.opacity(0.9))
            HStack(spacing: 0) {
                ForEach(vitalItems) { vitalHeroTile($0) }
            }
            let summary = WhoopleHealthRange.summarize(vitalItems.map(\.status))
            HStack(spacing: 8) {
                Image(systemName: summary.allInRange ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                    .foregroundStyle(summary.allInRange ? WhoopleRestylePalette.accentCyan : WhoopleRestylePalette.heroAmber)
                Text("\(summary.label.capitalized) · \(summary.detail)")
                    .font(WhoopType.caption(12))
                    .foregroundStyle(.white.opacity(0.82))
            }
        }
    }

    private func vitalHeroTile(_ item: WhoopleVitals.Item) -> some View {
        let (symbol, color): (String, Color) = {
            switch item.status {
            case .inRange: return ("checkmark.circle.fill", WhoopleRestylePalette.accentCyan)
            case .high, .low: return ("exclamationmark.circle.fill", WhoopleRestylePalette.heroAmber)
            case .noData: return ("minus.circle", Color.white.opacity(0.45))
            }
        }()
        return VStack(spacing: 7) {
            Image(systemName: item.icon)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.white.opacity(0.92))
            Text(item.title)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.8))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(item.valueText)
                .font(.system(size: 17, weight: .regular, design: .rounded))
                .foregroundStyle(WhoopleRestylePalette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
    }

    private var advancedLabsContent: some View {
        NavigationLink { LabBookView() } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Advanced labs")
                        .font(WhoopType.rowCaps(13))
                        .textCase(.uppercase)
                        .foregroundStyle(WhoopleRestyleCopy.title(colorScheme))
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
                }
                Text("Log lab results on this device and see them next to your Whoople data.")
                    .font(WhoopType.body(14))
                    .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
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
                WhoopStressGauge(level: stressLevel ?? 0, diameter: 56)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Stress monitor")
                        .font(WhoopType.rowCaps(13))
                        .textCase(.uppercase)
                        .foregroundStyle(WhoopleRestyleCopy.title(colorScheme))
                    Text(stressLine)
                        .font(WhoopType.body(14))
                        .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
            }
        }
        .buttonStyle(.plain)
    }

    private var stressLine: String {
        if stressLevel == nil { return "No data yet today" }
        return "\(WhoopleStress.valueText(stressLevel)) · \(WhoopleStress.label(stressLevel).capitalized)"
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