#if os(iOS)
import SwiftUI
import StrandDesign
import StrandAnalytics
import WhoopStore

/// Insights tab (replaces Community): a weekly report, and "What moves you" — the journal-vs-outcome
/// effects NOOP already computes, shown only once a behaviour has at least 5 "yes" and 5 "no" days.
struct WhoopInsightsView: View {
    @EnvironmentObject private var repo: Repository
    @StateObject private var vm = InsightsHubViewModel()
    @State private var outcome: InsightsHubViewModel.Outcome = .recovery
    @State private var tallies: [WhoopleImpactGate.Tally] = []
    @State private var showJournal = false

    private var today: String { Repository.localDayKey(Repository.logicalDay(Date())) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("INSIGHTS")
                    .font(WhoopType.labelCaps(13)).tracking(1.4).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).padding(.top, 8)

                WhoopWeeklyReportCard()
                moversSection
                NavigationLink { WeeklyDigestView() } label: { linkRow("Full week in review", "Monday-to-Sunday digest", "calendar") }
                    .buttonStyle(.plain)
                NavigationLink { WhoopWeeklyTrendsView() } label: { linkRow("Trends", "Week, month and year vs previous", "chart.line.uptrend.xyaxis") }
                    .buttonStyle(.plain)
                Color.clear.frame(height: 100)
            }
            .padding(.horizontal, WhoopIOSDesign.pageMargin)
        }
        .whoopPageBackground()
        .toolbar(.hidden, for: .navigationBar)
        .task(id: repo.refreshSeq) {
            await vm.load(repo: repo)
            tallies = WhoopleImpactGate.tally(await repo.journalEntries())
        }
        .onChange(of: outcome) { _, o in vm.rankFor(o) }
        .sheet(isPresented: $showJournal) {
            WhoopJournalView().presentationDetents([.large]).preferredColorScheme(.dark)
        }
    }

    // MARK: What moves you

    private var moversSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            WhoopSectionHeader("What moves you", showsChevron: false)
            Picker("Outcome", selection: $outcome) {
                ForEach(InsightsHubViewModel.Outcome.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)

            if tallies.isEmpty {
                WhoopCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("No journal answers yet").font(WhoopType.cardTitle(16)).foregroundStyle(.white)
                        Text("Log a few days of journal questions. Each behaviour unlocks once it has 5 yes days and 5 no days, so the comparison means something.")
                            .font(WhoopType.body(14)).foregroundStyle(WhoopIOSDesign.textSecondary)
                        Button { showJournal = true } label: {
                            Text("OPEN JOURNAL").font(WhoopType.labelCaps(12)).tracking(1).foregroundStyle(.black)
                                .frame(maxWidth: .infinity).padding(.vertical, 12).background(Capsule().fill(Color.white))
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
        WhoopCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(t.question).font(WhoopType.cardTitle(16)).foregroundStyle(.white)
                    Spacer()
                    if !t.unlocked {
                        Label("LOCKED", systemImage: "lock.fill")
                            .font(WhoopType.caption(10)).tracking(0.8).foregroundStyle(WhoopIOSDesign.textSecondary)
                    }
                }
                if t.unlocked, let r = ranked {
                    effectBody(r)
                } else if t.unlocked {
                    Text("Enough days logged. No clear effect on \(outcome.outcomeName.lowercased()) yet.")
                        .font(WhoopType.body(14)).foregroundStyle(WhoopIOSDesign.textSecondary)
                } else {
                    lockedBody(t)
                }
            }
        }
    }

    private func lockedBody(_ t: WhoopleImpactGate.Tally) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Unlocks at \(WhoopleImpactGate.needPerSide) yes and \(WhoopleImpactGate.needPerSide) no days.")
                .font(WhoopType.body(14)).foregroundStyle(WhoopIOSDesign.textSecondary)
            ProgressView(value: t.progress).tint(WhoopIOSDesign.strainBlue)
            HStack {
                Text("\(min(t.yes, 5))/5 yes").monospacedDigit()
                Spacer()
                Text("\(min(t.no, 5))/5 no").monospacedDigit()
            }
            .font(WhoopType.caption(11)).foregroundStyle(WhoopIOSDesign.textTertiary)
        }
    }

    private func effectBody(_ r: RankedEffect) -> some View {
        let e = r.effect
        let good = e.delta == 0 ? nil : ((e.delta > 0) == outcome.higherIsBetter)
        let tint = good == nil ? WhoopIOSDesign.textSecondary : (good! ? WhoopIOSDesign.recoveryGreen : WhoopIOSDesign.stressHigh)
        let arrow = e.delta > 0 ? "arrow.up" : (e.delta < 0 ? "arrow.down" : "arrow.right")
        let pct = e.pctChange.map { "\(Int(abs($0).rounded()))%" } ?? String(format: "%.1f", abs(e.delta))
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: arrow).font(.system(size: 13, weight: .bold)).foregroundStyle(tint)
                Text("\(pct) \(outcome.outcomeName)").font(WhoopType.metric(22)).foregroundStyle(tint)
            }
            Text(r.sentence()).font(WhoopType.body(14)).foregroundStyle(WhoopIOSDesign.textBody)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                stat("WITH", outcome.format(e.meanWith), "n = \(e.nWith)")
                stat("WITHOUT", outcome.format(e.meanWithout), "n = \(e.nWithout)")
            }
            Text("Association, not cause.").font(WhoopType.caption(11)).foregroundStyle(WhoopIOSDesign.textTertiary)
        }
    }

    private func stat(_ label: String, _ value: String, _ n: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(WhoopType.caption(10)).tracking(0.8).foregroundStyle(WhoopIOSDesign.textSecondary)
            Text(value).font(WhoopType.cardTitle(17)).foregroundStyle(.white)
            Text(n).font(WhoopType.caption(10)).foregroundStyle(WhoopIOSDesign.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(WhoopIOSDesign.cardRaised))
    }

    private func linkRow(_ title: String, _ detail: String, _ icon: String) -> some View {
        WhoopCard {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.system(size: 18)).foregroundStyle(WhoopIOSDesign.strainBlue).frame(width: 26)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(WhoopType.cardTitle(16)).foregroundStyle(.white)
                    Text(detail).font(WhoopType.caption(12)).foregroundStyle(WhoopIOSDesign.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(WhoopIOSDesign.textTertiary)
            }
        }
    }
}

// MARK: - Weekly report

/// Last 7 days vs the 7 before, per metric, from the same stored daily rows the rest of the app reads.
struct WhoopWeeklyReportCard: View {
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
            Line(id: "rec", title: "RECOVERY", icon: "bolt.heart.fill", tint: WhoopIOSDesign.recoveryGreen,
                 value: rec.currentMean.map { "\(Int($0.rounded()))%" } ?? "—", delta: rec.deltaPct, higherIsBetter: true),
            Line(id: "slp", title: "SLEEP", icon: "moon.fill", tint: WhoopIOSDesign.sleepBlue,
                 value: slp.currentMean.map { WhoopleSleepPlanner.durationLabel(minutes: $0) } ?? "—", delta: slp.deltaPct, higherIsBetter: true),
            Line(id: "str", title: "EFFORT", icon: "flame.fill", tint: WhoopIOSDesign.strainBlue,
                 value: str.currentMean.map { UnitFormatter.effortDisplay($0, scale: scale) } ?? "—", delta: str.deltaPct, higherIsBetter: true),
            Line(id: "hrv", title: "HRV", icon: "waveform.path.ecg", tint: WhoopIOSDesign.mint,
                 value: hrv.currentMean.map { "\(Int($0.rounded())) ms" } ?? "—", delta: hrv.deltaPct, higherIsBetter: true),
            Line(id: "rhr", title: "RESTING HR", icon: "heart.fill", tint: WhoopIOSDesign.recoveryRed,
                 value: rhr.currentMean.map { "\(Int($0.rounded())) bpm" } ?? "—", delta: rhr.deltaPct, higherIsBetter: false),
        ]
    }

    var body: some View {
        WhoopCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    WhoopSectionHeader("Weekly report", showsChevron: false)
                    Spacer()
                    Text("LAST 7 DAYS").font(WhoopType.caption(10)).tracking(0.8).foregroundStyle(WhoopIOSDesign.textSecondary)
                }
                ForEach(lines) { l in
                    HStack(spacing: 12) {
                        Image(systemName: l.icon).foregroundStyle(l.tint).frame(width: 22)
                        Text(l.title).font(WhoopType.labelCaps(12)).tracking(0.8).foregroundStyle(.white)
                        Spacer()
                        Text(l.value).font(WhoopType.cardTitle(15)).foregroundStyle(.white).monospacedDigit()
                        deltaChip(l)
                    }
                }
                Text("Change is against the 7 days before. Averages use only nights with data.")
                    .font(WhoopType.caption(11)).foregroundStyle(WhoopIOSDesign.textTertiary)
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
            .foregroundStyle(good ? WhoopIOSDesign.trendUp : WhoopIOSDesign.trendDown)
            .frame(width: 52, alignment: .trailing)
        } else {
            Text(l.delta == nil ? "—" : "flat").font(WhoopType.caption(11)).foregroundStyle(WhoopIOSDesign.textTertiary)
                .frame(width: 52, alignment: .trailing)
        }
    }
}
#endif
