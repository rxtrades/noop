#if os(iOS)
import SwiftUI
import StrandDesign
import StrandAnalytics
import WhoopStore

/// Insights tab (replaces Community): a weekly report, and "What moves you" — the journal-vs-outcome
/// effects NOOP already computes, shown only once a behaviour has at least 5 "yes" and 5 "no" days.
struct WhoopInsightsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var repo: Repository
    @StateObject private var vm = InsightsHubViewModel()
    @State private var outcome: InsightsHubViewModel.Outcome = .recovery
    @State private var tallies: [WhoopleImpactGate.Tally] = []
    @State private var showJournal = false

    private var today: String { Repository.localDayKey(Repository.logicalDay(Date())) }

    private var heroMoverLine: String? {
        if let top = vm.ranked.first {
            let e = top.effect
            guard let pct = e.pctChange, abs(pct) >= 0.5 else { return top.sentence() }
            let dir = e.delta < 0 ? "lower" : "higher"
            return "\(top.behavior): \(Int(abs(pct).rounded()))% \(dir) \(outcome.outcomeName.lowercased())"
        }
        if WhoopleRestyleDemo.isActive {
            return "Alcohol: 9% lower recovery"
        }
        return nil
    }

    var body: some View {
        WhoopleRestyleTabScaffold(
            title: "Insights",
            strongTabBarMask: true,
            usesStackedHeroSheet: true
        ) {
            EmptyView()
        } sheet: {
            WhoopInsightsSheetStack(
                heroMoverLine: heroMoverLine,
                moversSection: AnyView(moversSection)
            )
        }
        .task(id: repo.refreshSeq) {
            await vm.load(repo: repo)
            tallies = WhoopleImpactGate.tally(await repo.journalEntries())
        }
        .onChange(of: outcome) { _, o in vm.rankFor(o) }
        .onAppear { vm.rankFor(outcome) }
        .sheet(isPresented: $showJournal) {
            WhoopJournalView().presentationDetents([.large])
        }
    }

    // MARK: What moves you

    private var moversSection: some View {
        VStack(alignment: .leading, spacing: WhoopleRestyleLayout.cardStackSpacing) {
            WhoopleSectionHeader(title: "What moves you")
                .padding(.top, WhoopleRestyleLayout.sectionHeaderTop)
            Picker("Outcome", selection: $outcome) {
                ForEach(InsightsHubViewModel.Outcome.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)

            if tallies.isEmpty {
                WhoopleCreamCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("No journal answers yet")
                            .font(WhoopType.cardTitle(16))
                            .foregroundStyle(WhoopleRestyleCopy.title(colorScheme))
                        Text("Log a few days of journal questions. Each behaviour unlocks once it has 5 yes days and 5 no days, so the comparison means something.")
                            .font(WhoopType.body(14))
                            .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
                        Button { showJournal = true } label: {
                            Text("OPEN JOURNAL")
                                .font(WhoopType.labelCaps(12))
                                .tracking(1)
                                .foregroundStyle(WhoopleRestylePalette.ink)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Capsule().fill(Color.white))
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else {
                ForEach(tallies, id: \.question) { t in behaviourCard(t) }
            }
        }
    }

    @ViewBuilder private func behaviourCard(_ t: WhoopleImpactGate.Tally) -> some View {
        let ranked = vm.ranked.first { $0.behavior == t.question }
        WhoopleCreamCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(t.question)
                        .font(WhoopType.cardTitle(16))
                        .foregroundStyle(WhoopleRestyleCopy.title(colorScheme))
                    Spacer()
                    if !t.unlocked {
                        Label("LOCKED", systemImage: "lock.fill")
                            .font(WhoopType.caption(10))
                            .tracking(0.8)
                            .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
                    }
                }
                if t.unlocked, let r = ranked {
                    effectBody(r)
                } else if t.unlocked {
                    Text("Enough days logged. No clear effect on \(outcome.outcomeName.lowercased()) yet.")
                        .font(WhoopType.body(14))
                        .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
                } else {
                    lockedBody(t)
                }
            }
        }
    }

    private func lockedBody(_ t: WhoopleImpactGate.Tally) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Unlocks at \(WhoopleImpactGate.needPerSide) yes and \(WhoopleImpactGate.needPerSide) no days.")
                .font(WhoopType.body(14))
                .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
            ProgressView(value: t.progress).tint(WhoopleRestylePalette.accentCyan)
            HStack {
                Text("\(min(t.yes, 5))/5 yes").monospacedDigit()
                Spacer()
                Text("\(min(t.no, 5))/5 no").monospacedDigit()
            }
            .font(WhoopType.caption(11))
            .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
        }
    }

    private func effectBody(_ r: RankedEffect) -> some View {
        let e = r.effect
        let good = e.delta == 0 ? nil : ((e.delta > 0) == outcome.higherIsBetter)
        let tint = good == nil ? WhoopleRestyleCopy.body(colorScheme) : (good! ? WhoopleRestylePalette.accentCyan : WhoopleRestylePalette.heroAmber)
        let arrow = e.delta > 0 ? "arrow.up" : (e.delta < 0 ? "arrow.down" : "arrow.right")
        let pct = e.pctChange.map { "\(Int(abs($0).rounded()))%" } ?? String(format: "%.1f", abs(e.delta))
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: arrow).font(.system(size: 13, weight: .bold)).foregroundStyle(tint)
                Text("\(pct) \(outcome.outcomeName)").font(WhoopType.metric(22)).foregroundStyle(tint)
            }
            Text(r.sentence())
                .font(WhoopType.body(14))
                .foregroundStyle(WhoopleRestyleCopy.title(colorScheme))
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                stat("WITH", outcome.format(e.meanWith), "n = \(e.nWith)")
                stat("WITHOUT", outcome.format(e.meanWithout), "n = \(e.nWithout)")
            }
            Text("Association, not cause.")
                .font(WhoopType.caption(11))
                .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
        }
    }

    private func stat(_ label: String, _ value: String, _ n: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(WhoopType.caption(10)).tracking(0.8).foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
            Text(value).font(WhoopType.cardTitle(17)).foregroundStyle(WhoopleRestyleCopy.title(colorScheme))
            Text(n).font(WhoopType.caption(10)).foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(colorScheme == .dark ? 0.06 : 0.45))
        )
    }

    private func linkRow(_ title: String, _ detail: String, _ icon: String) -> some View {
        WhoopleCreamCard {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 18))
                    .foregroundStyle(WhoopleRestylePalette.accentCyan)
                    .frame(width: 26)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(WhoopType.cardTitle(16)).foregroundStyle(WhoopleRestyleCopy.title(colorScheme))
                    Text(detail).font(WhoopType.caption(12)).foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
            }
        }
    }
}

/// Single scroll column for the Insights cream sheet (avoids ViewBuilder limits and keeps every section in hierarchy).
private struct WhoopInsightsSheetStack: View {
    @Environment(\.colorScheme) private var colorScheme
    var heroMoverLine: String?
    var moversSection: AnyView

    var body: some View {
        Group {
            if let line = heroMoverLine {
                WhoopleCreamCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("What moves you")
                            .font(WhoopType.labelCaps())
                            .tracking(WhoopType.labelTracking)
                            .textCase(.uppercase)
                            .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                        Text(line)
                            .font(WhoopType.cardTitle(17))
                            .foregroundStyle(WhoopleRestyleCopy.title(colorScheme))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            WhoopleInsightsDashboardSections()
            WhoopWeeklyReportCard()
            moversSection
            NavigationLink { WeeklyDigestView() } label: {
                WhoopInsightsLinkRow(
                    title: "Full week in review",
                    detail: "Monday-to-Sunday digest",
                    systemImage: "calendar"
                )
            }
            .buttonStyle(.plain)
            NavigationLink { WhoopWeeklyTrendsView() } label: {
                WhoopInsightsLinkRow(
                    title: "Trends",
                    detail: "Week, month and year vs previous",
                    systemImage: "chart.line.uptrend.xyaxis"
                )
            }
            .buttonStyle(.plain)
        }
    }
}

private struct WhoopInsightsLinkRow: View {
    @Environment(\.colorScheme) private var colorScheme
    var title: String
    var detail: String
    var systemImage: String

    var body: some View {
        WhoopleCreamCard {
            HStack(spacing: 14) {
                Image(systemName: systemImage)
                    .font(.system(size: 18))
                    .foregroundStyle(WhoopleRestylePalette.accentCyan)
                    .frame(width: 26)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(WhoopType.cardTitle(16)).foregroundStyle(WhoopleRestyleCopy.title(colorScheme))
                    Text(detail).font(WhoopType.caption(12)).foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
            }
        }
    }
}

// MARK: - Weekly report

/// Last 7 days vs the 7 before, per metric, from the same stored daily rows the rest of the app reads.
struct WhoopWeeklyReportCard: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var repo: Repository
    @AppStorage(UnitPrefs.effortScaleKey) private var effortScaleRaw = EffortScale.whoop.rawValue

    private struct Line: Identifiable {
        let id: String; let title: String; let icon: String; let tint: Color
        let value: String; let delta: Double?; let higherIsBetter: Bool
    }

    private var today: String { Repository.localDayKey(Repository.logicalDay(Date())) }

    private func series(_ f: (DailyMetric) -> Double?) -> [String: Double] {
        Dictionary(repo.days.compactMap { d in f(d).map { (d.day, $0) } }, uniquingKeysWith: { $1 })
    }

    private var lines: [Line] {
        let scale = UnitPrefs.resolveEffortScale(effortScaleRaw)
        func week(_ f: (DailyMetric) -> Double?) -> WhoopleTrendRange.Summary {
            WhoopleTrendRange.week.summarize(series(f), endingAt: today)
        }
        let rec = week { $0.recovery }, slp = week { $0.totalSleepMin }, str = week { $0.strain }
        let hrv = week { $0.avgHrv }, rhr = week { $0.restingHr.map(Double.init) }
        return [
            Line(id: "rec", title: "RECOVERY", icon: "bolt.heart.fill", tint: WhoopleRestylePalette.accentCyan,
                 value: rec.currentMean.map { "\(Int($0.rounded()))%" } ?? WhoopleRestyleCopy.noData, delta: rec.deltaPct, higherIsBetter: true),
            Line(id: "slp", title: "SLEEP", icon: "moon.fill", tint: WhoopleRestylePalette.accentCyan,
                 value: slp.currentMean.map { WhoopleSleepPlanner.durationLabel(minutes: $0) } ?? WhoopleRestyleCopy.noData, delta: slp.deltaPct, higherIsBetter: true),
            Line(id: "str", title: "EFFORT", icon: "flame.fill", tint: WhoopleRestylePalette.heroAmber,
                 value: str.currentMean.map { UnitFormatter.effortDisplay($0, scale: scale) } ?? WhoopleRestyleCopy.noData, delta: str.deltaPct, higherIsBetter: true),
            Line(id: "hrv", title: "HRV", icon: "waveform.path.ecg", tint: WhoopleRestylePalette.accentCyan,
                 value: hrv.currentMean.map { "\(Int($0.rounded())) ms" } ?? WhoopleRestyleCopy.noData, delta: hrv.deltaPct, higherIsBetter: true),
            Line(id: "rhr", title: "RESTING HR", icon: "heart.fill", tint: WhoopleRestylePalette.heroAmberSoft,
                 value: rhr.currentMean.map { "\(Int($0.rounded())) bpm" } ?? WhoopleRestyleCopy.noData, delta: rhr.deltaPct, higherIsBetter: false),
        ]
    }

    var body: some View {
        WhoopleCreamCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Weekly report")
                        .font(WhoopType.cardTitle(17))
                        .foregroundStyle(WhoopleRestyleCopy.title(colorScheme))
                    Spacer()
                    Text("LAST 7 DAYS")
                        .font(WhoopType.caption(10))
                        .tracking(0.8)
                        .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
                }
                ForEach(lines) { l in
                    HStack(spacing: 12) {
                        Image(systemName: l.icon).foregroundStyle(l.tint).frame(width: 22)
                        Text(l.title)
                            .font(WhoopType.labelCaps(12))
                            .tracking(0.8)
                            .foregroundStyle(WhoopleRestyleCopy.title(colorScheme))
                        Spacer()
                        Text(l.value)
                            .font(WhoopType.cardTitle(15))
                            .foregroundStyle(WhoopleRestyleCopy.title(colorScheme))
                            .monospacedDigit()
                        deltaChip(l)
                    }
                }
                Text("Change is against the 7 days before. Averages use only nights with data.")
                    .font(WhoopType.caption(11))
                    .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
            }
        }
    }

    @ViewBuilder private func deltaChip(_ l: Line) -> some View {
        if let d = l.delta, abs(d) >= 0.5 {
            let good = (d > 0) == l.higherIsBetter
            HStack(spacing: 2) {
                Image(systemName: d > 0 ? "arrow.up" : "arrow.down").font(.system(size: 9, weight: .bold))
                Text("\(Int(abs(d).rounded()))%").font(WhoopType.caption(11)).monospacedDigit()
            }
            .foregroundStyle(good ? WhoopleRestylePalette.accentCyan : WhoopleRestylePalette.heroAmber)
            .frame(width: 52, alignment: .trailing)
        } else {
            Text(l.delta == nil ? WhoopleRestyleCopy.noData : "flat")
                .font(WhoopType.caption(11))
                .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
                .frame(width: 52, alignment: .trailing)
        }
    }
}
#endif
