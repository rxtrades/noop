#if os(iOS)
import SwiftUI
import Charts
import StrandDesign
import StrandAnalytics
import WhoopStore

/// Whoople Workouts: the full list plus a per-workout detail (HR graph, avg/max, time in zone).
/// Reads the same stores as `WhoopLatestWorkoutsCard`, the Live Activity and the Live HR banner; it adds no new data path.
struct WhoopWorkoutsListView: View {
    @EnvironmentObject private var repo: Repository
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.whoopleRestyleActive) private var whoopleRestyleActive
    @AppStorage(UnitPrefs.effortScaleKey) private var effortScaleRaw = EffortScale.whoop.rawValue
    @State private var rows: [WorkoutRow] = []
    @State private var loaded = false
    @State private var showAdd = false

    var body: some View {
        Group {
            if whoopleRestyleActive {
                WhooplePushPageShell(contextLine: "WORKOUTS") {
                    workoutsList
                }
                .navigationBarBackButtonHidden(true)
            } else {
                ScrollView { workoutsList
                    .padding(WhoopIOSDesign.pageMargin)
                    .padding(.bottom, 40)
                }
                .whoopPageBackground()
                .navigationTitle("Workouts")
                .navigationBarTitleDisplayMode(.inline)
                .toolbarColorScheme(nil, for: .navigationBar)
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAdd = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showAdd) {
            ManualWorkoutSheet(editing: nil) { row, replacing in
                Task { await repo.saveManualWorkout(row, replacing: replacing); await load() }
            }
        }
        .task(id: repo.refreshSeq) { await load() }
    }

    private var workoutsList: some View {
        VStack(spacing: 10) {
                if rows.isEmpty {
                    WhoopCard {
                        Text(loaded ? "No workouts yet. Start an activity from Home, or add one by hand."
                                    : "Loading workouts…")
                            .font(WhoopType.body(14)).foregroundStyle(WhoopIOSDesign.textSecondary)
                    }
                } else {
                    ForEach(rows, id: \.startTs) { w in
                        NavigationLink(destination: WhoopWorkoutDetailView(workout: w)) {
                            WhoopCard {
                                WhoopWorkoutRowView(workout: w, scale: UnitPrefs.resolveEffortScale(effortScaleRaw))
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
    }

    private func load() async {
        rows = await repo.workoutRows(days: 365).sorted { $0.startTs > $1.startTs }
        loaded = true
    }
}

struct WhoopWorkoutRowView: View {
    let workout: WorkoutRow
    let scale: EffortScale

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(WhoopIOSDesign.strainBlue.opacity(0.22)).frame(width: 44, height: 44)
                Image(systemName: sportSymbol(workout.sport)).foregroundStyle(WhoopIOSDesign.strainBlue)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(workout.sport.uppercased()).font(WhoopType.labelCaps(12)).foregroundStyle(WhoopleRestylePalette.ink)
                Text(Self.dateLabel(workout.startTs)).font(WhoopType.caption()).foregroundStyle(WhoopIOSDesign.textSecondary)
            }
            Spacer(minLength: 6)
            HStack(spacing: 10) {
                if let s = workout.strain { chip(UnitFormatter.effortDisplay(s, scale: scale), "EFFORT", WhoopIOSDesign.strainBlue) }
                if let d = workout.durationS { chip("\(Int(d) / 60)m", "TIME", .white) }
                if let hr = workout.avgHr { chip("\(hr)", "AVG HR", .white) }
            }
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
                .foregroundStyle(WhoopIOSDesign.textTertiary)
        }
    }

    private func chip(_ v: String, _ l: String, _ tint: Color) -> some View {
        VStack(spacing: 1) {
            Text(v).font(WhoopType.rowCaps(13)).foregroundStyle(tint)
            Text(l).font(WhoopType.caption(8)).foregroundStyle(WhoopIOSDesign.textSecondary)
        }
    }

    static func dateLabel(_ ts: Int) -> String {
        let f = DateFormatter()
        f.dateFormat = "EEE, MMM d · h:mm a"
        return f.string(from: Date(timeIntervalSince1970: TimeInterval(ts)))
    }
}

struct WhoopWorkoutDetailView: View {
    let workout: WorkoutRow

    @EnvironmentObject private var repo: Repository
    @EnvironmentObject private var profileStore: ProfileStore
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.whoopleRestyleActive) private var whoopleRestyleActive
    @AppStorage(UnitPrefs.effortScaleKey) private var effortScaleRaw = EffortScale.whoop.rawValue
    @State private var buckets: [HRBucket] = []
    @State private var zoneMinutes: [Double]?
    @State private var loaded = false

    private static let zoneColors: [Color] = [
        Color(hex: "#7BA1BB"), Color(hex: "#0093E7"), Color(hex: "#16EC06"), Color(hex: "#ECA800"), Color(hex: "#D4001C"),
    ]

    private var zoneSet: HRZoneSet { profileStore.hrZoneSet }

    /// Sampled HR is preferred; imported zone percentages are the fallback; otherwise there is nothing to show.
    private var zones: [Double]? {
        if let zoneMinutes { return zoneMinutes }
        guard let p = WorkoutZones.percents(workout.zonesJSON) else { return nil }
        let dur = (workout.durationS ?? Double(workout.endTs - workout.startTs)) / 60
        return p.map { $0 * dur / 100 }
    }

    private var avgHr: Int? {
        if let a = workout.avgHr { return a }
        guard !buckets.isEmpty else { return nil }
        return Int((buckets.map(\.bpm).reduce(0, +) / Double(buckets.count)).rounded())
    }

    private var maxHr: Int? {
        if let m = workout.maxHr { return m }
        return buckets.map(\.maxBpm).max().map { Int($0.rounded()) }
    }

    var body: some View {
        Group {
            if whoopleRestyleActive {
                WhooplePushPageShell(contextLine: workout.sport.uppercased()) {
                    workoutDetail
                }
                .navigationBarBackButtonHidden(true)
            } else {
                ScrollView {
                    workoutDetail
                        .padding(WhoopIOSDesign.pageMargin)
                        .padding(.bottom, 40)
                }
                .whoopPageBackground()
                .navigationTitle(workout.sport.capitalized)
                .navigationBarTitleDisplayMode(.inline)
                .toolbarColorScheme(nil, for: .navigationBar)
            }
        }
        .task { await load() }
    }

    private var workoutDetail: some View {
        VStack(spacing: 16) {
            header
            statsCard
            graphCard
            zonesCard
        }
    }

    private var header: some View {
        VStack(spacing: 6) {
            Image(systemName: sportSymbol(workout.sport)).font(.system(size: 30)).foregroundStyle(WhoopIOSDesign.strainBlue)
            Text(WhoopWorkoutRowView.dateLabel(workout.startTs)).font(WhoopType.body(14)).foregroundStyle(WhoopIOSDesign.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var statsCard: some View {
        let scale = UnitPrefs.resolveEffortScale(effortScaleRaw)
        let dur = workout.durationS ?? Double(workout.endTs - workout.startTs)
        return WhoopCard {
            VStack(spacing: 16) {
                HStack {
                    stat("EFFORT", workout.strain.map { UnitFormatter.effortDisplay($0, scale: scale) } ?? WhoopleRestyleCopy.noData, WhoopIOSDesign.strainBlue)
                    stat("DURATION", dur > 0 ? WhoopleSleepPlanner.durationLabel(minutes: dur / 60) : WhoopleRestyleCopy.noData)
                    stat("CALORIES", workout.energyKcal.map { "\(Int($0.rounded()))" } ?? WhoopleRestyleCopy.noData)
                }
                HStack {
                    stat("AVG HR", avgHr.map(String.init) ?? WhoopleRestyleCopy.noData)
                    stat("MAX HR", maxHr.map(String.init) ?? WhoopleRestyleCopy.noData)
                    stat("DISTANCE", workout.distanceM.map { String(format: "%.2f km", $0 / 1000) } ?? WhoopleRestyleCopy.noData)
                }
            }
        }
    }

    private func stat(_ t: String, _ v: String, _ tint: Color = .white) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(t).font(WhoopType.caption(10)).tracking(0.6).foregroundStyle(WhoopIOSDesign.textSecondary)
            Text(v).font(WhoopType.metric(22)).foregroundStyle(tint).monospacedDigit()
                .minimumScaleFactor(0.7).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var graphCard: some View {
        WhoopCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("HEART RATE").font(WhoopType.rowCaps(12)).tracking(0.8).foregroundStyle(WhoopIOSDesign.textSecondary)
                if buckets.count < 2 {
                    Text(loaded ? "No heart-rate samples were recorded for this workout."
                                : "Reading heart rate…")
                        .font(WhoopType.body(14)).foregroundStyle(WhoopIOSDesign.textBody)
                } else {
                    let lo = max(0, (buckets.map(\.minBpm).min() ?? 60) - 10)
                    let hi = (buckets.map(\.maxBpm).max() ?? 180) + 10
                    Chart {
                        ForEach(zoneSet.zones, id: \.number) { z in
                            if z.lower > lo && z.lower < hi {
                                RuleMark(y: .value("Zone", z.lower))
                                    .foregroundStyle(Self.zoneColors[z.number - 1].opacity(0.35))
                                    .lineStyle(StrokeStyle(lineWidth: 0.8, dash: [3, 3]))
                                    .annotation(position: .trailing, alignment: .leading) {
                                        Text("Z\(z.number)").font(.system(size: 9, weight: .semibold))
                                            .foregroundStyle(Self.zoneColors[z.number - 1])
                                    }
                            }
                        }
                        ForEach(buckets, id: \.ts) { b in
                            LineMark(x: .value("Time", Date(timeIntervalSince1970: TimeInterval(b.ts))),
                                     y: .value("BPM", b.bpm))
                                .foregroundStyle(WhoopIOSDesign.recoveryRed)
                                .interpolationMethod(.monotone)
                        }
                    }
                    .chartYScale(domain: lo...hi)
                    .chartYAxis { AxisMarks(position: .leading) { _ in
                        AxisGridLine().foregroundStyle(WhoopIOSDesign.gridLine)
                        AxisValueLabel().foregroundStyle(WhoopIOSDesign.textSecondary)
                    } }
                    .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                        AxisValueLabel(format: .dateTime.hour().minute()).foregroundStyle(WhoopIOSDesign.textSecondary)
                    } }
                    .frame(height: 180)
                }
            }
        }
    }

    private var zonesCard: some View {
        WhoopCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("TIME IN ZONE").font(WhoopType.rowCaps(12)).tracking(0.8).foregroundStyle(WhoopIOSDesign.textSecondary)
                if let zones, zones.contains(where: { $0 > 0 }) {
                    let peak = max(zones.max() ?? 1, 0.1)
                    ForEach(0..<5, id: \.self) { i in
                        HStack(spacing: 10) {
                            Text("Z\(i + 1)").font(WhoopType.caption(12)).foregroundStyle(Self.zoneColors[i]).frame(width: 24, alignment: .leading)
                            GeometryReader { g in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(WhoopIOSDesign.ringTrack)
                                    Capsule().fill(Self.zoneColors[i]).frame(width: zones[i] > 0 ? max(6, g.size.width * zones[i] / peak) : 0)
                                }
                            }
                            .frame(height: 8)
                            Text(WhoopleSleepPlanner.durationLabel(minutes: zones[i]))
                                .font(WhoopType.caption(12)).monospacedDigit().foregroundStyle(WhoopleRestylePalette.ink)
                                .frame(width: 52, alignment: .trailing)
                        }
                    }
                    if zoneSet.source == "tanaka" {
                        Text("Zones use an age-based max HR of \(Int(zoneSet.maxHR)) bpm. Set yours in Profile for exact zones.")
                            .font(WhoopType.caption(11)).foregroundStyle(WhoopIOSDesign.textTertiary)
                    }
                } else {
                    Text(loaded ? "No zone data for this workout." : "Reading zones…")
                        .font(WhoopType.body(14)).foregroundStyle(WhoopIOSDesign.textBody)
                }
            }
        }
    }

    private func load() async {
        buckets = await repo.workoutHrBuckets(from: workout.startTs, to: workout.endTs, source: workout.source)
        zoneMinutes = await repo.workoutZoneMinutes(from: workout.startTs, to: workout.endTs,
                                                    zoneSet: zoneSet, source: workout.source)
        loaded = true
    }
}
#endif
