#if os(iOS)
import SwiftUI
import StrandDesign
import StrandAnalytics
import WhoopStore

/// WHOOP Weekly Trends (Mobbin 080): Recovery bars + HRV line + RHR, each linking to Trend View.
struct WhoopWeeklyTrendsView: View {
    @EnvironmentObject private var repo: Repository
    @Environment(\.scrollToTopSignal) private var scrollToTopSignal
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.whoopleRestyleActive) private var whoopleRestyleActive

    @State private var weekOffset = 0
    @State private var range: WhoopleTrendRange = .week
    @AppStorage(UnitPrefs.effortScaleKey) private var effortScaleRaw = EffortScale.whoop.rawValue

    private var weekDays: [DailyMetric] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        // Align to week containing today - offset, Mon-first labels like Mobbin
        let anchor = cal.date(byAdding: .day, value: -7 * weekOffset, to: today) ?? today
        let weekday = cal.component(.weekday, from: anchor) // 1=Sun
        let daysFromMonday = (weekday + 5) % 7
        let monday = cal.date(byAdding: .day, value: -daysFromMonday - (weekOffset == 0 ? 0 : 0), to: anchor)
            ?? anchor
        // For offset weeks, recompute monday of that week:
        let weekStart: Date = {
            let base = cal.date(byAdding: .day, value: -7 * weekOffset, to: today) ?? today
            let wd = cal.component(.weekday, from: base)
            let fromMon = (wd + 5) % 7
            return cal.date(byAdding: .day, value: -fromMon, to: base) ?? base
        }()
        _ = monday
        let f = DateFormatter()
        f.calendar = cal
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        let keys = (0..<7).compactMap { i -> String? in
            guard let d = cal.date(byAdding: .day, value: i, to: weekStart) else { return nil }
            return f.string(from: d)
        }
        let byDay = Dictionary(uniqueKeysWithValues: repo.days.map { ($0.day, $0) })
        return keys.map { key in
            byDay[key] ?? DailyMetric(
                day: key, totalSleepMin: nil, efficiency: nil, deepMin: nil, remMin: nil, lightMin: nil,
                disturbances: nil, restingHr: nil, avgHrv: nil, recovery: nil, strain: nil, exerciseCount: nil
            )
        }
    }

    private var rangeLabel: String {
        if weekOffset == 0 { return "THIS WEEK TO TODAY" }
        let f = DateFormatter()
        f.dateFormat = "MMM d"
        guard let first = weekDays.first.flatMap({ date(from: $0.day) }),
              let last = weekDays.last.flatMap({ date(from: $0.day) }) else {
            return "WEEK"
        }
        return "\(f.string(from: first).uppercased()) TO \(f.string(from: last).uppercased())"
    }

    var body: some View {
        if whoopleRestyleActive {
            WhooplePushPageShell(contextLine: "WEEKLY TRENDS") {
                weeklyStack
            }
        } else {
            legacyWeeklyScroll
        }
    }

    private var legacyWeeklyScroll: some View {
        ScrollViewReader { proxy in
            ScrollView {
                weeklyStack
                    .padding(.horizontal, WhoopIOSDesign.pageMargin)
                    .padding(.top, 8)
                    .padding(.bottom, 110)
            }
            .whoopPageBackground()
            .onChange(of: scrollToTopSignal) { _, _ in
                withAnimation(.easeOut(duration: 0.35)) {
                    proxy.scrollTo("whoopWeeklyTop", anchor: .top)
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private var weeklyStack: some View {
        VStack(alignment: .leading, spacing: 16) {
            Color.clear.frame(height: 1).id("whoopWeeklyTop")
            HStack {
                if !whoopleRestyleActive {
                    Text(range == .week ? "Weekly Trends" : "Trends")
                        .font(WhoopType.title(28))
                        .foregroundStyle(WhoopleRestylePalette.ink)
                }
                        Spacer()
                        HStack(spacing: 10) {
                            if range == .week {
                            Button { weekOffset += 1 } label: {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(WhoopIOSDesign.inkValue(colorScheme, whoople: whoopleRestyleActive))
                            }
                            .buttonStyle(.plain)
                            Button {
                                weekOffset = max(0, weekOffset - 1)
                            } label: {
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(WhoopIOSDesign.inkValue(colorScheme, whoople: whoopleRestyleActive))
                            }
                            .buttonStyle(.plain)
                            .disabled(weekOffset == 0)
                            .opacity(weekOffset == 0 ? 0.35 : 1)
                            }
                        }
                    }

                    Picker("Range", selection: $range) {
                        ForEach(WhoopleTrendRange.allCases) { r in Text(r.rawValue).tag(r) }
                    }
                    .pickerStyle(.segmented)

                    if range != .week {
                        rangeCards
                    } else {
                    Text(rangeLabel)
                        .font(WhoopType.labelCaps(12))
                        .tracking(0.8)
                        .foregroundStyle(WhoopIOSDesign.inkSecondary(colorScheme, whoople: whoopleRestyleActive))

                    NavigationLink(value: TabRoute.whoopTrend("recovery")) {
                        WhoopWeeklyBarCard(
                            title: "RECOVERY",
                            days: weekDays,
                            values: weekDays.map { $0.recovery },
                            highlightLast: weekOffset == 0,
                            colorFor: { score in
                                whoopleRestyleActive
                                    ? WhoopleRestylePalette.ringRecovery
                                    : WhoopIOSDesign.recoveryAccent(score: score)
                            },
                            format: { "\(Int($0.rounded()))" }
                        )
                    }
                    .buttonStyle(.plain)

                    NavigationLink(value: TabRoute.whoopTrend("hrv")) {
                        WhoopWeeklyLineCard(
                            title: "HEART RATE VARIABILITY",
                            days: weekDays,
                            values: weekDays.map { $0.avgHrv },
                            highlightLast: weekOffset == 0,
                            lineColor: WhoopIOSDesign.sleepBlue,
                            format: { String(format: "%.0f", $0) }
                        )
                    }
                    .buttonStyle(.plain)

                    NavigationLink(value: TabRoute.whoopTrend("rhr")) {
                        WhoopWeeklyLineCard(
                            title: "RESTING HEART RATE",
                            days: weekDays,
                            values: weekDays.map { $0.restingHr.map(Double.init) },
                            highlightLast: weekOffset == 0,
                            lineColor: Color(hex: "#FF6B6B"),
                            format: { "\(Int($0.rounded()))" }
                        )
                    }
                    .buttonStyle(.plain)

                    NavigationLink(value: TabRoute.whoopTrend("strain")) {
                        WhoopWeeklyBarCard(
                            title: "STRAIN",
                            days: weekDays,
                            values: weekDays.map { $0.strain },
                            highlightLast: weekOffset == 0,
                            colorFor: { _ in WhoopIOSDesign.strainBlue },
                            format: { UnitFormatter.effortDisplay($0, scale: UnitPrefs.resolveEffortScale(effortScaleRaw)) }
                        )
                    }
                    .buttonStyle(.plain)

                    NavigationLink(value: TabRoute.whoopTrend("sleep_performance")) {
                        WhoopWeeklyBarCard(
                            title: "SLEEP PERFORMANCE",
                            days: weekDays,
                            values: weekDays.map { $0.totalSleepMin == nil ? nil : AnalyticsEngine.Rest.composite(daily: $0) },
                            highlightLast: weekOffset == 0,
                            colorFor: { _ in WhoopIOSDesign.sleepBlue },
                            format: { "\(Int($0.rounded()))" }
                        )
                    }
                    .buttonStyle(.plain)
                    }
        }
        .padding(.bottom, whoopleRestyleActive ? 8 : 0)
    }

    private struct RangeMetric {
        let title: String, route: String, color: Color, decimals: Int
        var scaleEffort = false
        let value: (DailyMetric) -> Double?
    }

    private var rangeMetrics: [RangeMetric] {[
        .init(title: "RECOVERY", route: "recovery",
              color: whoopleRestyleActive ? WhoopleRestylePalette.ringRecovery : WhoopIOSDesign.recoveryGreen,
              decimals: 0, value: { $0.recovery }),
        .init(title: "HEART RATE VARIABILITY", route: "hrv", color: WhoopIOSDesign.sleepBlue, decimals: 0, value: { $0.avgHrv }),
        .init(title: "RESTING HEART RATE", route: "rhr", color: Color(hex: "#FF6B6B"), decimals: 0, value: { $0.restingHr.map(Double.init) }),
        .init(title: "STRAIN", route: "strain", color: WhoopIOSDesign.strainBlue, decimals: 0, scaleEffort: true, value: { $0.strain }),
        .init(title: "SLEEP PERFORMANCE", route: "sleep_performance", color: WhoopIOSDesign.sleepBlue, decimals: 0,
              value: { $0.totalSleepMin == nil ? nil : AnalyticsEngine.Rest.composite(daily: $0) }),
    ]}

    @ViewBuilder private var rangeCards: some View {
        let today = Repository.localDayKey(Repository.logicalDay(Date()))
        ForEach(rangeMetrics, id: \.title) { m in
            let series = Dictionary(repo.days.compactMap { d in m.value(d).map { (d.day, $0) } },
                                    uniquingKeysWith: { $1 })
            NavigationLink(value: TabRoute.whoopTrend(m.route)) {
                WhoopRangeCard(title: m.title, range: range, summary: range.summarize(series, endingAt: today),
                               color: m.color, decimals: m.decimals,
                               format: m.scaleEffort ? { UnitFormatter.effortDisplay($0, scale: UnitPrefs.resolveEffortScale(effortScaleRaw)) } : nil)
            }
            .buttonStyle(.plain)
        }
    }

    private func date(from key: String) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.date(from: key)
    }
}

struct WhoopWeeklyBarCard: View {
    var title: String
    var days: [DailyMetric]
    var values: [Double?]
    var highlightLast: Bool
    var colorFor: (Double) -> Color
    var format: (Double) -> String

    var body: some View {
        WhoopCard {
            VStack(alignment: .leading, spacing: 12) {
                WhoopSectionHeader(LocalizedStringKey(title), showsChevron: true)
                GeometryReader { geo in
                    let n = max(values.count, 1)
                    let slot = geo.size.width / CGFloat(n)
                    let maxV = max(values.compactMap { $0 }.max() ?? 1, 1)
                    HStack(alignment: .bottom, spacing: 0) {
                        ForEach(Array(values.enumerated()), id: \.offset) { i, v in
                            let isLast = i == values.count - 1
                            VStack(spacing: 4) {
                                if let v {
                                    Text(format(v))
                                        .font(WhoopType.caption(9))
                                        .foregroundStyle(colorFor(v))
                                        .monospacedDigit()
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.7)
                                } else {
                                    Text(" ")
                                        .font(WhoopType.caption(9))
                                }
                                ZStack(alignment: .bottom) {
                                    if highlightLast && isLast {
                                        RoundedRectangle(cornerRadius: 4)
                                            .fill(WhoopIOSDesign.surfaceList.opacity(0.55))
                                            .frame(width: slot * 0.72, height: geo.size.height - 36)
                                    }
                                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                                        .fill(v.map(colorFor) ?? WhoopIOSDesign.ringTrack)
                                        .frame(
                                            width: slot * 0.45,
                                            height: max(4, CGFloat((v ?? 0) / maxV) * (geo.size.height - 52))
                                        )
                                }
                                .frame(height: geo.size.height - 36, alignment: .bottom)
                                Text(dayLabel(days[safe: i]?.day))
                                    .font(WhoopType.caption(9))
                                    .foregroundStyle(isLast && highlightLast ? .white : WhoopIOSDesign.textSecondary)
                            }
                            .frame(width: slot)
                        }
                    }
                }
                .frame(height: 160)
            }
        }
    }

    private func dayLabel(_ key: String?) -> String {
        guard let key else { return "" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        guard let d = f.date(from: key) else { return "" }
        let out = DateFormatter()
        out.dateFormat = "EEE d"
        return out.string(from: d)
    }
}

struct WhoopWeeklyLineCard: View {
    var title: String
    var days: [DailyMetric]
    var values: [Double?]
    var highlightLast: Bool
    var lineColor: Color
    var format: (Double) -> String

    var body: some View {
        WhoopCard {
            VStack(alignment: .leading, spacing: 12) {
                WhoopSectionHeader(LocalizedStringKey(title), showsChevron: true)
                GeometryReader { geo in
                    let pts = values.enumerated().compactMap { i, v -> (Int, Double)? in
                        guard let v else { return nil }
                        return (i, v)
                    }
                    let w = geo.size.width
                    let h = geo.size.height - 24
                    let n = max(values.count, 2)
                    let lo = (pts.map(\.1).min() ?? 0) - 5
                    let hi = (pts.map(\.1).max() ?? 1) + 5
                    let span = max(hi - lo, 1)

                    ZStack {
                        if highlightLast {
                            let x = w * CGFloat(n - 1) / CGFloat(n - 1)
                            Rectangle()
                                .fill(WhoopIOSDesign.surfaceList.opacity(0.45))
                                .frame(width: w / CGFloat(n) * 0.7, height: h)
                                .position(x: x - (w / CGFloat(n) * 0.15), y: h / 2)
                        }
                        if pts.count >= 2 {
                            Path { path in
                                for (j, pair) in pts.enumerated() {
                                    let x = w * CGFloat(pair.0) / CGFloat(n - 1)
                                    let y = h * (1 - CGFloat((pair.1 - lo) / span))
                                    if j == 0 { path.move(to: CGPoint(x: x, y: y)) }
                                    else { path.addLine(to: CGPoint(x: x, y: y)) }
                                }
                            }
                            .stroke(lineColor, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))

                            ForEach(Array(pts.enumerated()), id: \.offset) { _, pair in
                                let x = w * CGFloat(pair.0) / CGFloat(n - 1)
                                let y = h * (1 - CGFloat((pair.1 - lo) / span))
                                Circle()
                                    .fill(lineColor)
                                    .frame(width: 7, height: 7)
                                    .position(x: x, y: y)
                                Text(format(pair.1))
                                    .font(WhoopType.caption(9))
                                    .foregroundStyle(lineColor)
                                    .position(x: x, y: max(8, y - 12))
                            }
                        }
                    }
                    .frame(height: h)

                    HStack(spacing: 0) {
                        ForEach(Array(days.enumerated()), id: \.offset) { i, d in
                            Text(dayLabel(d.day))
                                .font(WhoopType.caption(9))
                                .foregroundStyle(WhoopIOSDesign.textSecondary)
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
                .frame(height: 160)
            }
        }
    }

    private func dayLabel(_ key: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        guard let d = f.date(from: key) else { return "" }
        let out = DateFormatter()
        out.dateFormat = "EEE d"
        return out.string(from: d)
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

#endif

#if os(iOS)
/// Month / Year card: mean for the window, change vs the previous window, and the bucketed bars (gaps stay gaps).
struct WhoopRangeCard: View {
    let title: String
    let range: WhoopleTrendRange
    let summary: WhoopleTrendRange.Summary
    let color: Color
    let decimals: Int
    var format: ((Double) -> String)?

    private func fmt(_ v: Double) -> String { format?(v) ?? String(format: "%.\(decimals)f", v) }

    var body: some View {
        WhoopCard {
            VStack(alignment: .leading, spacing: 12) {
                WhoopSectionHeader(LocalizedStringKey(title), showsChevron: true)
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(summary.currentMean.map(fmt) ?? WhoopleRestyleCopy.noData)
                        .font(WhoopType.metric(30)).foregroundStyle(WhoopleRestylePalette.ink).monospacedDigit()
                    if let d = summary.deltaPct {
                        Text(String(format: "%@%.0f%% %@", d >= 0 ? "+" : "−", abs(d), range.previousLabel))
                            .font(WhoopType.caption(11)).foregroundStyle(WhoopIOSDesign.textSecondary)
                    } else {
                        Text(summary.currentMean == nil ? "No data in this window" : "No earlier period to compare")
                            .font(WhoopType.caption(11)).foregroundStyle(WhoopIOSDesign.textTertiary)
                    }
                }
                let vals = summary.buckets
                let maxV = max(vals.compactMap { $0 }.max() ?? 1, 1)
                HStack(alignment: .bottom, spacing: range == .month ? 2 : 4) {
                    ForEach(Array(vals.enumerated()), id: \.offset) { _, v in
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(v == nil ? WhoopIOSDesign.ringTrack : color)
                            .frame(height: v == nil ? 3 : max(3, CGFloat(v! / maxV) * 70))
                            .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 70, alignment: .bottom)
            }
        }
    }
}
#endif
