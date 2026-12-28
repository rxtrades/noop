#if os(iOS)
import SwiftUI
import StrandDesign
import WhoopStore

/// Whoople profile: real streaks, personal records, goals and totals computed from the on-device
/// store. No levels, badges or membership — nothing here is invented.
struct WhoopProfileView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.whoopleRestyleActive) private var whoopleRestyleActive
    @EnvironmentObject private var repo: Repository
    @AppStorage("noop.displayName") private var displayName = ""
    @AppStorage("whoople.goal.steps") private var stepGoal = 8000
    @AppStorage(UnitPrefs.effortScaleKey) private var effortScaleRaw = EffortScale.whoop.rawValue

    @State private var journalDays: Set<String> = []
    @State private var workoutCount = 0

    private var name: String {
        let t = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? "Athlete" : t
    }

    private var today: String { Repository.localDayKey(Repository.logicalDay(Date())) }
    private var needMin: Double { Double(WindDownNudge.sleepNeedMinutes) }

    private var wear: Set<String> { WhoopleStreaks.wearDays(repo.days) }
    private var sleepGoalDays: Set<String> {
        WhoopleStreaks.daysMeeting(Dictionary(repo.days.compactMap { d in d.totalSleepMin.map { (d.day, $0) } },
                                              uniquingKeysWith: { $1 }), atLeast: needMin)
    }
    private var stepGoalDays: Set<String> {
        WhoopleStreaks.daysMeeting(Dictionary(repo.days.compactMap { d in d.steps.map { (d.day, Double($0)) } },
                                              uniquingKeysWith: { $1 }), atLeast: Double(max(stepGoal, 1)))
    }
    private var records: WhoopleStreaks.Records { WhoopleStreaks.records(days: repo.days) }

    var body: some View {
        Group {
            if whoopleRestyleActive {
                WhooplePushPageShell(contextLine: "MY PROFILE") {
                    profileSections
                }
                .navigationBarBackButtonHidden(true)
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        header
                        profileSections
                            .padding(.horizontal, WhoopIOSDesign.pageMargin)
                            .padding(.top, 8)
                            .padding(.bottom, 48)
                    }
                }
                .background(WhoopIOSDesign.bgBottom.ignoresSafeArea())
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .principal) {
                        Text("PROFILE").font(WhoopType.labelCaps(13)).tracking(1.3).foregroundStyle(WhoopleRestylePalette.ink)
                    }
                }
                .toolbarColorScheme(nil, for: .navigationBar)
                .toolbarBackground(.hidden, for: .navigationBar)
            }
        }
        .task(id: repo.refreshSeq) { await load() }
    }

    private var profileSections: some View {
        VStack(alignment: .leading, spacing: 18) {
            if whoopleRestyleActive {
                WhoopleCreamCard { profileHeaderCard }
            } else {
                header
            }
            streaksSection
            goalsSection
            recordsSection
            totalsSection
        }
        .padding(.horizontal, whoopleRestyleActive ? 0 : WhoopIOSDesign.pageMargin)
        .padding(.top, whoopleRestyleActive ? 0 : 8)
        .padding(.bottom, whoopleRestyleActive ? 0 : 48)
    }

    private var profileHeaderCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(name)
                .font(WhoopType.title(28))
                .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
            Text("\(wear.count) wear days logged")
                .font(WhoopType.body(14))
                .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func load() async {
        let entries = await repo.journalEntries(days: 400)
        journalDays = Set(entries.filter { $0.question != "Notes" }.map(\.day))
        workoutCount = await repo.workoutRows(days: 365).count
    }

    // MARK: Header

    private var header: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(colors: [Color(hex: "#263135"), Color(hex: "#191E22"), WhoopIOSDesign.bgBottom],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: 220)
                .ignoresSafeArea(edges: .top)
            VStack(spacing: 10) {
                ZStack {
                    Circle().fill(WhoopIOSDesign.cardRaised).frame(width: 84, height: 84)
                        .overlay(Circle().stroke(Color.white.opacity(0.18), lineWidth: 1))
                    Text(String(name.prefix(1)).uppercased())
                        .font(.system(size: 34, weight: .semibold, design: .rounded)).foregroundStyle(WhoopleRestylePalette.ink)
                }
                Text(name).font(WhoopType.title(24)).foregroundStyle(WhoopleRestylePalette.ink)
                Text(repo.days.first.map { "Tracking since \(Self.sinceLabel($0.day))" } ?? "No data yet")
                    .font(WhoopType.caption(12)).foregroundStyle(WhoopIOSDesign.textSecondary)
                    .padding(.bottom, 14)
            }
        }
    }

    private static func sinceLabel(_ key: String) -> String {
        guard let d = WhoopleDays.date(key) else { return key }
        let f = DateFormatter(); f.dateFormat = "MMM d, yyyy"; f.timeZone = TimeZone(identifier: "UTC")
        return f.string(from: d)
    }

    // MARK: Streaks

    private var streaksSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            WhoopSectionHeader("Streaks", showsChevron: false)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                streakTile("Wear", "figure.mind.and.body", wear)
                streakTile("Journal", "list.clipboard", journalDays)
                streakTile("Sleep goal", "moon.fill", sleepGoalDays)
                streakTile("Step goal", "figure.walk", stepGoalDays)
            }
        }
    }

    private func streakTile(_ title: String, _ icon: String, _ days: Set<String>) -> some View {
        let cur = WhoopleStreaks.consecutive(days, endingAt: today)
        let best = WhoopleStreaks.longest(days)
        return WhoopCard {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: icon).font(.system(size: 13)).foregroundStyle(WhoopIOSDesign.textSecondary)
                    Text(title.uppercased()).font(WhoopType.caption(10)).tracking(0.8).foregroundStyle(WhoopIOSDesign.textSecondary)
                }
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    if cur > 0 { Image(systemName: "flame.fill").foregroundStyle(WhoopIOSDesign.streakFlame).font(.system(size: 16)) }
                    Text("\(cur)").font(WhoopType.metric(30)).foregroundStyle(WhoopleRestylePalette.ink).monospacedDigit()
                    Text(cur == 1 ? "day" : "days").font(WhoopType.caption(12)).foregroundStyle(WhoopIOSDesign.textSecondary)
                }
                Text("Best: \(best)").font(WhoopType.caption(11)).foregroundStyle(WhoopIOSDesign.textTertiary)
            }
        }
    }

    // MARK: Goals

    private var goalsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            WhoopSectionHeader("Goals", showsChevron: false)
            WhoopCard {
                VStack(alignment: .leading, spacing: 14) {
                    Stepper(value: $stepGoal, in: 2000...30000, step: 500) {
                        Text("Daily steps: \(stepGoal.formatted())").font(WhoopType.body(15)).foregroundStyle(WhoopleRestylePalette.ink)
                    }
                    HStack {
                        Text("Sleep need").font(WhoopType.body(15)).foregroundStyle(WhoopleRestylePalette.ink)
                        Spacer()
                        Text(WhoopleSleepPlanner.durationLabel(minutes: needMin))
                            .font(WhoopType.cardTitle(15)).foregroundStyle(WhoopleRestylePalette.ink)
                    }
                    Text("Sleep need is set in Smart Alarm and drives your bedtime plan.")
                        .font(WhoopType.caption(11)).foregroundStyle(WhoopIOSDesign.textTertiary)
                }
            }
        }
    }

    // MARK: Records

    private var recordsSection: some View {
        let r = records
        let scale = UnitPrefs.resolveEffortScale(effortScaleRaw)
        return VStack(alignment: .leading, spacing: 10) {
            WhoopSectionHeader("Personal records", showsChevron: false)
            WhoopCard {
                VStack(alignment: .leading, spacing: 12) {
                    recordRow("Best recovery", r.bestRecovery.map { "\(Int($0.value.rounded()))%" }, r.bestRecovery?.day)
                    recordRow("Peak effort", r.peakStrain.map { UnitFormatter.effortDisplay($0.value, scale: scale) }, r.peakStrain?.day)
                    recordRow("Longest sleep", r.longestSleep.map { WhoopleSleepPlanner.durationLabel(minutes: $0.value) }, r.longestSleep?.day)
                    recordRow("Lowest resting HR", r.lowestRHR.map { "\(Int($0.value)) bpm" }, r.lowestRHR?.day)
                    recordRow("Highest HRV", r.highestHRV.map { "\(Int($0.value.rounded())) ms" }, r.highestHRV?.day)
                }
            }
        }
    }

    private func recordRow(_ title: String, _ value: String?, _ day: String?) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(WhoopType.body(14)).foregroundStyle(WhoopIOSDesign.textBody)
                if let day { Text(Self.sinceLabel(day)).font(WhoopType.caption(11)).foregroundStyle(WhoopIOSDesign.textTertiary) }
            }
            Spacer()
            Text(value ?? "—").font(WhoopType.cardTitle(16)).foregroundStyle(WhoopleRestylePalette.ink)
        }
    }

    // MARK: Totals

    private var totalsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            WhoopSectionHeader("Totals", showsChevron: false)
            HStack(spacing: 10) {
                total("\(wear.count)", "NIGHTS SCORED")
                total("\(workoutCount)", "WORKOUTS (1Y)")
                total("\(journalDays.count)", "JOURNAL DAYS")
            }
        }
    }

    private func total(_ v: String, _ label: String) -> some View {
        WhoopCard {
            VStack(alignment: .leading, spacing: 4) {
                Text(v).font(WhoopType.metric(24)).foregroundStyle(WhoopleRestylePalette.ink).monospacedDigit()
                Text(label).font(WhoopType.caption(9)).tracking(0.6).foregroundStyle(WhoopIOSDesign.textSecondary)
            }
        }
    }
}

#endif
