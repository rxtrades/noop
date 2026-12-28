#if os(iOS)
import SwiftUI
import StrandDesign
import StrandAnalytics
import WhoopStore

/// Whoople "Latest workouts" card + its "Customize workouts" sheet.
///
/// Adapted from upstream #2902's workout feed (window, row count, per-row chips) into the Whoople look.
/// Persists through the shared `TodayLayoutPrefs` keys, so the stored values stay byte-compatible with
/// upstream NOOP backups. Only the workout feed is taken from #2902, not its card/margin restyle.
struct WhoopLatestWorkoutsCard: View {
    @EnvironmentObject private var repo: Repository
    @AppStorage(TodayLayoutPrefs.workoutsCountKey) private var count = TodayLayoutPrefs.defaultWorkoutsCount
    @AppStorage(TodayLayoutPrefs.workoutsWindowDaysKey) private var windowDays = TodayLayoutPrefs.defaultWorkoutsWindowDays
    @AppStorage(TodayLayoutPrefs.workoutsFieldsKey) private var fieldsRaw = ""
    @AppStorage(UnitPrefs.effortScaleKey) private var effortScaleRaw = EffortScale.whoop.rawValue

    @State private var rows: [WorkoutRow] = []
    @State private var showCustomize = false

    private var fields: Set<WorkoutField> { TodayLayoutPrefs.decodeWorkoutFields(fieldsRaw) }
    private var feed: [WorkoutRow] {
        let windowed = TodayView.recentWorkoutsFeed(rows, windowDays: windowDays)
        return Array(windowed.sorted { $0.startTs > $1.startTs }
            .prefix(TodayLayoutPrefs.clampedWorkoutsCount(count)))
    }

    var body: some View {
        WhoopCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    WhoopSectionHeader("Latest Workouts", showsChevron: false)
                    Spacer(minLength: 8)
                    Text(TodayView.workoutsWindowLabel(windowDays).uppercased())
                        .font(WhoopType.caption(10))
                        .tracking(0.8)
                        .foregroundStyle(WhoopIOSDesign.textSecondary)
                    Button { showCustomize = true } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(WhoopIOSDesign.strainBlue)
                            .frame(width: 32, height: 32)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Customize workouts")
                }
                if feed.isEmpty {
                    Text("No workouts in this window yet")
                        .font(WhoopType.body(14))
                        .foregroundStyle(WhoopIOSDesign.textSecondary)
                        .padding(.vertical, 4)
                } else {
                    NavigationLink(value: TabRoute.workouts) {
                        Text("SEE ALL WORKOUTS")
                            .font(WhoopType.caption(10)).tracking(0.8)
                            .foregroundStyle(WhoopIOSDesign.strainBlue)
                    }
                    .buttonStyle(.plain)
                    ForEach(Array(feed.enumerated()), id: \.offset) { _, w in
                        NavigationLink(destination: WhoopWorkoutDetailView(workout: w)) { row(w) }
                            .buttonStyle(.plain)
                    }
                }
            }
        }
        .task { await load() }
        .sheet(isPresented: $showCustomize) {
            WhoopCustomizeWorkoutsSheet()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .onChange(of: windowDays) { _, _ in Task { await load() } }
    }

    private func load() async {
        // The widest selectable window is a year; load that once and window it in memory.
        rows = await repo.workoutRows(days: 365)
    }

    private func row(_ w: WorkoutRow) -> some View {
        let scale = UnitPrefs.resolveEffortScale(effortScaleRaw)
        return HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(WhoopIOSDesign.strainBlue.opacity(0.22))
                    .frame(width: 44, height: 44)
                Image(systemName: sportSymbol(w.sport)).foregroundStyle(WhoopIOSDesign.strainBlue)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(w.sport.uppercased())
                    .font(WhoopType.labelCaps(12))
                    .foregroundStyle(WhoopleRestylePalette.ink)
                Text(dateLabel(w))
                    .font(WhoopType.caption())
                    .foregroundStyle(WhoopIOSDesign.textSecondary)
            }
            Spacer(minLength: 6)
            HStack(spacing: 10) {
                if fields.contains(.strain), let s = w.strain {
                    chip(UnitFormatter.effortDisplay(s, scale: scale), "EFFORT", WhoopIOSDesign.strainBlue)
                }
                if fields.contains(.duration), let d = w.durationS {
                    chip("\(Int(d) / 60)m", "TIME", .white)
                }
                if fields.contains(.heartRate), let hr = w.avgHr {
                    chip("\(hr)", "AVG HR", .white)
                }
                if fields.contains(.calories), let kcal = w.energyKcal {
                    chip("\(Int(kcal.rounded()))", "KCAL", .white)
                }
            }
        }
    }

    private func chip(_ value: String, _ label: String, _ tint: Color) -> some View {
        VStack(spacing: 1) {
            Text(value).font(WhoopType.rowCaps(13)).foregroundStyle(tint)
            Text(label).font(WhoopType.caption(8)).foregroundStyle(WhoopIOSDesign.textSecondary)
        }
    }

    private func dateLabel(_ w: WorkoutRow) -> String {
        let f = DateFormatter()
        f.dateFormat = "EEE, MMM d · h:mm a"
        return f.string(from: Date(timeIntervalSince1970: TimeInterval(w.startTs)))
    }
}

/// "Customize workouts": window, how many rows, and which chips each row shows.
struct WhoopCustomizeWorkoutsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(TodayLayoutPrefs.workoutsCountKey) private var count = TodayLayoutPrefs.defaultWorkoutsCount
    @AppStorage(TodayLayoutPrefs.workoutsWindowDaysKey) private var windowDays = TodayLayoutPrefs.defaultWorkoutsWindowDays
    @AppStorage(TodayLayoutPrefs.workoutsFieldsKey) private var fieldsRaw = ""

    private func binding(_ field: WorkoutField) -> Binding<Bool> {
        Binding(
            get: { TodayLayoutPrefs.decodeWorkoutFields(fieldsRaw).contains(field) },
            set: { on in
                var set = TodayLayoutPrefs.decodeWorkoutFields(fieldsRaw)
                if on { set.insert(field) } else if set.count > 1 { set.remove(field) }
                fieldsRaw = TodayLayoutPrefs.encodeWorkoutFields(set)
            }
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("CUSTOMIZE WORKOUTS")
                    .font(WhoopType.labelCaps(13)).tracking(1.4).foregroundStyle(WhoopleRestylePalette.ink)
                    .frame(maxWidth: .infinity)
                Text("Choose how many workouts the feed lists and how far back it reaches.")
                    .font(WhoopType.body(14)).foregroundStyle(WhoopIOSDesign.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .center).multilineTextAlignment(.center)

                WhoopCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("WINDOW").font(WhoopType.rowCaps(12)).foregroundStyle(WhoopIOSDesign.textSecondary)
                        Picker("Window", selection: Binding(
                            get: { TodayLayoutPrefs.snapWorkoutsWindowDays(windowDays) },
                            set: { windowDays = $0 })) {
                            ForEach(TodayLayoutPrefs.workoutsWindowOptions, id: \.self) { days in
                                Text(TodayView.workoutsWindowLabel(days)).tag(days)
                            }
                        }
                        .pickerStyle(.segmented)
                        Stepper(value: $count,
                                in: TodayLayoutPrefs.minWorkoutsCount...TodayLayoutPrefs.maxWorkoutsCount) {
                            Text("Workouts shown: \(TodayLayoutPrefs.clampedWorkoutsCount(count))")
                                .font(WhoopType.body(15)).foregroundStyle(WhoopleRestylePalette.ink)
                        }
                    }
                }

                WhoopCard {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("WORKOUT DETAILS").font(WhoopType.rowCaps(12)).foregroundStyle(WhoopIOSDesign.textSecondary)
                        toggle("Effort", "Shows the effort score on each workout row.", .strain)
                        toggle("Duration", "Shows how long each workout took.", .duration)
                        toggle("Heart rate", "Shows the average heart rate recorded.", .heartRate)
                        toggle("Calories", "Shows the calories burned by each workout.", .calories)
                    }
                }

                HStack(spacing: 12) {
                    Button {
                        count = TodayLayoutPrefs.defaultWorkoutsCount
                        windowDays = TodayLayoutPrefs.defaultWorkoutsWindowDays
                        fieldsRaw = TodayLayoutPrefs.encodeWorkoutFields(Set(WorkoutField.allCases))
                    } label: {
                        Text("RESET").font(WhoopType.labelCaps(13)).tracking(1)
                            .foregroundStyle(WhoopleRestylePalette.ink).frame(maxWidth: .infinity).padding(.vertical, 14)
                            .background(Capsule().fill(WhoopIOSDesign.surfaceList))
                    }
                    Button { dismiss() } label: {
                        Text("DONE").font(WhoopType.labelCaps(13)).tracking(1)
                            .foregroundStyle(.black).frame(maxWidth: .infinity).padding(.vertical, 14)
                            .background(Capsule().fill(Color.white))
                    }
                }
                .buttonStyle(.plain)
            }
            .padding(WhoopIOSDesign.pageMargin)
        }
        .background(WhoopIOSDesign.bgBase.ignoresSafeArea())
    }

    private func toggle(_ title: String, _ detail: String, _ field: WorkoutField) -> some View {
        Toggle(isOn: binding(field)) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(WhoopType.body(15)).foregroundStyle(WhoopleRestylePalette.ink)
                Text(detail).font(WhoopType.caption(12)).foregroundStyle(WhoopIOSDesign.textSecondary)
            }
        }
        .tint(WhoopIOSDesign.strainBlue)
        .padding(.vertical, 6)
    }
}
#endif
