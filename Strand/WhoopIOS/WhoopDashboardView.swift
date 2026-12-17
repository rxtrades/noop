#if os(iOS)
import SwiftUI
import StrandDesign
import StrandAnalytics
import WhoopStore

/// WHOOP "My Dashboard" — one card per metric with baseline + trend (Mobbin 079).
struct WhoopDashboardView: View {
    @EnvironmentObject private var repo: Repository
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.whoopleRestyleActive) private var whoopleRestyleActive
    @AppStorage("whoople.goal.steps") private var stepGoal = 8000
    @AppStorage("whoople.dashboard.order") private var orderRaw = ""
    @AppStorage("whoople.dashboard.hidden") private var hiddenRaw = ""
    @AppStorage(UnitPrefs.effortScaleKey) private var effortScaleRaw = EffortScale.whoop.rawValue
    @State private var customizing = false

    var body: some View {
        Group {
            if whoopleRestyleActive {
                WhooplePushPageShell(contextLine: "MY DASHBOARD") { dashboardContent }
            } else {
                ScrollView { dashboardContent }
                    .whoopPageBackground()
                    .navigationTitle("Dashboard")
                    .navigationBarTitleDisplayMode(.inline)
            }
        }
        .sheet(isPresented: $customizing) {
            WhoopDashboardCustomizeSheet(rows: rows.map { ($0.id, $0.title) }, orderRaw: $orderRaw, hiddenRaw: $hiddenRaw)
                .preferredColorScheme(whoopleRestyleActive ? nil : .dark)
        }
    }

    private var dashboardContent: some View {
        VStack(alignment: .leading, spacing: WhoopIOSDesign.cardGap) {
            HStack {
                if !whoopleRestyleActive {
                    Text("My Dashboard")
                        .font(WhoopType.title(20))
                        .foregroundStyle(WhoopIOSDesign.inkPrimary(colorScheme, whoople: whoopleRestyleActive))
                }
                Spacer()
                Button { customizing = true } label: {
                    HStack(spacing: 4) {
                        Text("CUSTOMIZE")
                            .font(WhoopType.labelCaps(11))
                            .tracking(0.8)
                        Image(systemName: "pencil")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(WhoopIOSDesign.inkSecondary(colorScheme, whoople: whoopleRestyleActive))
                }
                .buttonStyle(.plain)
            }
            .padding(.bottom, whoopleRestyleActive ? 0 : 4)

            ForEach(visibleRows) { row in
                NavigationLink(value: TabRoute.whoopTrend(row.key)) {
                    WhoopDashboardMetricRow(
                        icon: row.icon,
                        title: row.title,
                        value: row.value,
                        baseline: row.baseline,
                        trend: row.trend
                    )
                }
                .buttonStyle(.plain)
            }

            NavigationLink(value: TabRoute.metricExplorer) {
                WhoopCard {
                    WhoopSectionHeader("Explore all metrics")
                }
            }
            .buttonStyle(.plain)
            .padding(.top, 8)
        }
        .padding(.horizontal, whoopleRestyleActive ? 0 : WhoopIOSDesign.pageMargin)
        .padding(.top, whoopleRestyleActive ? 0 : 12)
        .padding(.bottom, whoopleRestyleActive ? 8 : 110)
    }

    private var visibleRows: [Row] {
        let hidden = Set(hiddenRaw.split(separator: ",").map(String.init))
        let order = orderRaw.split(separator: ",").map(String.init)
        let base = rows.filter { !hidden.contains($0.id) }
        return base.sorted { a, b in
            (order.firstIndex(of: a.id) ?? Int.max, rows.firstIndex { $0.id == a.id } ?? 0)
                < (order.firstIndex(of: b.id) ?? Int.max, rows.firstIndex { $0.id == b.id } ?? 0)
        }
    }

    private struct Row: Identifiable {
        let id: String
        let key: String
        let icon: String
        let title: String
        let value: String
        let baseline: String?
        let trend: WhoopTrendDirection
    }

    private var rows: [Row] {
        let today = repo.today ?? repo.days.last
        let hrv = today?.avgHrv
        let hrvBase = repo.chargeBaselines?.hrv.baseline
        let rhr = today?.restingHr
        let rhrBase = repo.chargeBaselines.map { Int($0.restingHR.baseline.rounded()) }

        func trend(current: Double?, baseline: Double?, higherIsBetter: Bool) -> WhoopTrendDirection {
            guard let current, let baseline, baseline > 0 else { return .flat }
            let delta = current - baseline
            if abs(delta / baseline) < 0.03 { return .flat }
            let up = delta > 0
            if higherIsBetter { return up ? .upGood : .downBad }
            return up ? .upBad : .downGood
        }

        return [
            Row(id: "rhr", key: "rhr", icon: "heart.fill", title: "RESTING HEART RATE",
                value: rhr.map { "\($0)" } ?? WhoopleRestyleCopy.noData,
                baseline: rhrBase.map { "\($0)" },
                trend: trend(current: rhr.map(Double.init), baseline: rhrBase.map(Double.init), higherIsBetter: false)),
            Row(id: "steps", key: "steps", icon: "figure.walk", title: "STEPS",
                value: today?.steps.map { formatted($0) } ?? WhoopleRestyleCopy.noData,
                baseline: formatted(stepGoal) + " goal",
                trend: trend(current: today?.steps.map(Double.init), baseline: Double(stepGoal), higherIsBetter: true)),
            Row(id: "hrv", key: "hrv", icon: "waveform.path.ecg", title: "HEART RATE VARIABILITY",
                value: hrv.map { String(format: "%.0f", $0) } ?? WhoopleRestyleCopy.noData,
                baseline: hrvBase.map { String(format: "%.0f", $0) },
                trend: trend(current: hrv, baseline: hrvBase, higherIsBetter: true)),
            Row(id: "kcal", key: "energy_kcal", icon: "flame.fill", title: "CALORIES",
                value: today?.activeKcalEst.map { formatted(Int($0.rounded())) } ?? WhoopleRestyleCopy.noData,
                baseline: kcalBaseline.map { formatted(Int($0.rounded())) },
                trend: trend(current: today?.activeKcalEst, baseline: kcalBaseline, higherIsBetter: true)),
            Row(id: "recovery", key: "recovery", icon: "heart.circle", title: "RECOVERY",
                value: today?.recovery.map { "\(Int($0.rounded()))%" } ?? WhoopleRestyleCopy.noData,
                baseline: nil,
                trend: .flat),
            Row(id: "strain", key: "strain", icon: "flame", title: "STRAIN",
                value: today?.strain.map { UnitFormatter.effortDisplay($0, scale: UnitPrefs.resolveEffortScale(effortScaleRaw)) } ?? WhoopleRestyleCopy.noData,
                baseline: nil,
                trend: .flat),
            Row(id: "sleep", key: "sleep_total_min", icon: "moon.zzz", title: "ASLEEP TIME",
                value: today?.totalSleepMin.map { formatSleep($0) } ?? WhoopleRestyleCopy.noData,
                baseline: nil,
                trend: .flat),
        ]
    }

    /// Mean of the 14 days before today; nil until there is any history (never a hard-coded number).
    private var kcalBaseline: Double? {
        let v = repo.days.dropLast().suffix(14).compactMap(\.activeKcalEst).filter { $0 > 0 }
        return v.isEmpty ? nil : v.reduce(0, +) / Double(v.count)
    }

    private func formatted(_ n: Int) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        return f.string(from: NSNumber(value: n)) ?? "\(n)"
    }

    private func formatSleep(_ minutes: Double) -> String {
        let h = Int(minutes) / 60
        let m = Int(minutes) % 60
        return String(format: "%d:%02d", h, m)
    }
}

/// Show / hide and reorder dashboard metrics; persisted in AppStorage (comma-separated ids).
struct WhoopDashboardCustomizeSheet: View {
    let rows: [(String, String)]
    @Binding var orderRaw: String
    @Binding var hiddenRaw: String
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.whoopleRestyleActive) private var whoopleRestyleActive
    @State private var order: [String] = []

    private var titles: [String: String] { Dictionary(uniqueKeysWithValues: rows) }

    var body: some View {
        NavigationStack {
            List {
                ForEach(order, id: \.self) { id in
                    Toggle(titles[id] ?? id, isOn: Binding(
                        get: { !hidden.contains(id) },
                        set: { on in
                            var h = hidden
                            if on { h.remove(id) } else { h.insert(id) }
                            hiddenRaw = h.sorted().joined(separator: ",")
                        }))
                        .tint(WhoopIOSDesign.strainBlue)
                }
                .onMove { from, to in
                    order.move(fromOffsets: from, toOffset: to)
                    orderRaw = order.joined(separator: ",")
                }
            }
            .environment(\.editMode, .constant(.active))
            .scrollContentBackground(.hidden)
            .background {
                if whoopleRestyleActive {
                    WhoopleRestylePalette.canvasBackground(colorScheme).ignoresSafeArea()
                } else {
                    WhoopIOSDesign.bgBase
                }
            }
            .navigationTitle("Customize")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Reset") { orderRaw = ""; hiddenRaw = ""; order = rows.map(\.0) }
                }
                ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } }
            }
        }
        .onAppear {
            let saved = orderRaw.split(separator: ",").map(String.init).filter { titles[$0] != nil }
            order = saved + rows.map(\.0).filter { !saved.contains($0) }
        }
    }

    private var hidden: Set<String> { Set(hiddenRaw.split(separator: ",").map(String.init)) }
}

#endif
