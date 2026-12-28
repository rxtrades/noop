#if os(iOS)
import SwiftUI
import StrandDesign
import StrandAnalytics

/// Whoople restyle hydration (mockup 04): hero ring in glass, fl oz quick-add, cream-sheet history + log.
struct WhoopleHydrationShell: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var repo: Repository
    @EnvironmentObject private var profile: ProfileStore

    @State private var totalML: Double = 0
    @State private var history: [(day: String, value: Double)] = []
    @State private var entries: [HydrationEntry] = []
    @State private var reloadTick = 0
    @State private var ringFraction: Double = 0

    @AppStorage(UnitPrefs.systemKey) private var unitSystemRaw = UnitSystem.metric.rawValue

    private var volumeSystem: HydrationGoal.VolumeSystem {
        HydrationGoal.VolumeSystem(rawValue: unitSystemRaw) ?? .metric
    }

    private var goalML: Int {
        if WhoopleRestyleDemo.isActive {
            return HydrationGoal.millilitres(fromFluidOunces: Double(WhoopleRestyleDemo.demoGoalFlOz))
        }
        return repo.hydrationGoalML(profileSex: profile.sex)
    }

    private var displayTotalML: Double {
        if WhoopleRestyleDemo.isActive, totalML < 1 {
            return Double(HydrationGoal.millilitres(fromFluidOunces: Double(WhoopleRestyleDemo.demoTotalFlOz)))
        }
        return totalML
    }

    private var fraction: Double { HydrationGoal.fraction(totalML: displayTotalML, goalML: goalML) }
    private var goalTotalText: String { HydrationGoal.formatTotal(ml: Double(goalML), system: volumeSystem) }

    var body: some View {
        VStack(spacing: 0) {
            heroColumn
            WhoopleCreamSheet {
                ScrollView {
                    VStack(alignment: .leading, spacing: WhoopleRestyleLayout.cardStackSpacing) {
                        sevenDayBars
                        todayLogList
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollIndicators(.hidden)
                .whoopleScrollTabBarOverlayClearance()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(WhoopleRestylePalette.canvasBackground(colorScheme).ignoresSafeArea())
        .whoopleTabBarContentVeil()
        .task(id: reloadTick) { await reload() }
        .onChange(of: fraction) { _, f in
            withAnimation(WhoopIOSDesign.ringFill) { ringFraction = f }
        }
        .onAppear {
            ringFraction = fraction
        }
    }

    private var heroColumn: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Hydration")
                    .font(WhoopType.title(30))
                    .foregroundStyle(WhoopleRestylePalette.ink)
                Text("Your fluid intake today, on this iPhone only.")
                    .font(WhoopType.body(14))
                    .foregroundStyle(.white.opacity(0.82))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 16)

            WhoopleGlassCard {
                VStack(spacing: 12) {
                    WhoopleRestyleMetricRing(
                        fraction: ringFraction,
                        displayValue: displayValue,
                        format: displayFormat,
                        accent: WhoopleRestylePalette.ringStrain,
                        valueSuffix: displaySuffix,
                        diameter: 100,
                        lineWidth: 3.5,
                        onHeroGlass: true
                    )
                    Text("of \(goalTotalText)")
                        .font(WhoopType.caption(12))
                        .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                    Text("\(Int((fraction * 100).rounded()))% of today's goal")
                        .font(WhoopType.caption(11))
                        .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 20)

            quickAddPills
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 8)
        }
        .background {
            WhoopleHeroBackground()
                .ignoresSafeArea(edges: .top)
        }
    }

    private var displayValue: Double {
        switch volumeSystem {
        case .metric:
            return HydrationGoal.litres(fromML: displayTotalML)
        case .imperial:
            return HydrationGoal.fluidOunces(fromML: displayTotalML)
        }
    }

    private var displayFormat: (Double) -> String {
        switch volumeSystem {
        case .metric:
            return { String(format: "%.1f", $0) }
        case .imperial:
            return { HydrationGoal.formatFluidOunces($0) }
        }
    }

    private var displaySuffix: String? {
        volumeSystem == .metric ? "L" : nil
    }

    @ViewBuilder private var quickAddPills: some View {
        let chips = HydrationGoal.quickAmounts(system: volumeSystem)
        HStack(spacing: 10) {
            ForEach(Array(chips.enumerated()), id: \.offset) { _, chip in
                Button {
                    Task { await add(ml: chip.ml) }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "drop")
                            .font(.system(size: 11, weight: .medium))
                        Text(chip.title)
                            .font(WhoopType.caption(11))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 10)
                    .background(
                        Capsule(style: .continuous)
                            .fill(colorScheme == .dark ? Color.white.opacity(0.1) : Color.white.opacity(0.72))
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var sevenDayBars: some View {
        WhoopleCreamCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Last 7 days")
                    .font(WhoopType.labelCaps())
                    .textCase(.uppercase)
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                if history.isEmpty {
                    Text("No history yet.")
                        .font(WhoopType.caption(12))
                        .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                } else {
                    let ceiling = max(Double(max(goalML, 1)), history.map(\.value).max() ?? 0, 1)
                    let lastIndex = history.count - 1
                    HStack(alignment: .bottom, spacing: 10) {
                        ForEach(Array(history.enumerated()), id: \.element.day) { idx, bar in
                            VStack(spacing: 6) {
                                ZStack(alignment: .bottom) {
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(WhoopleRestylePalette.secondaryText(colorScheme).opacity(0.15))
                                        .frame(height: 88)
                                    let frac = min(1.0, max(0.0, bar.value / ceiling))
                                    let displayFrac = max(0.14, frac)
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(
                                            idx == lastIndex
                                                ? WhoopleRestylePalette.accentCyan
                                                : WhoopleRestylePalette.heroAmberSoft.opacity(0.92)
                                        )
                                        .frame(height: max(10, 88 * CGFloat(displayFrac)))
                                }
                                Text(weekdayInitial(bar.day))
                                    .font(WhoopType.caption(10))
                                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private var todayLogList: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Today's log")
                .font(WhoopType.labelCaps())
                .textCase(.uppercase)
                .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
            if entries.isEmpty {
                Text("No drinks logged yet.")
                    .font(WhoopType.caption(12))
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(entries.enumerated()), id: \.element.id) { idx, entry in
                        HStack {
                            Image(systemName: "drop.fill")
                                .foregroundStyle(WhoopleRestylePalette.accentCyan)
                            Text(entryTimeFmt.string(from: entry.loggedAt))
                                .font(WhoopType.body(14))
                                .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                            Spacer()
                            Text(HydrationGoal.formatAmount(ml: Double(entry.amountMl), system: volumeSystem))
                                .font(WhoopType.cardTitle(15))
                                .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                        }
                        .padding(.vertical, 8)
                        if idx < entries.count - 1 {
                            Divider().opacity(0.25)
                        }
                    }
                }
            }
        }
    }

    private var entryTimeFmt: DateFormatter { AppClock.hourMinuteFormatter() }

    private static let dayKeyParser: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private static let weekdayAbbrev: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = "EEE"
        return f
    }()

    private func weekdayInitial(_ dayKey: String) -> String {
        guard let date = Self.dayKeyParser.date(from: dayKey) else { return "·" }
        return String(Self.weekdayAbbrev.string(from: date).prefix(1))
    }

    private func add(ml: Int) async {
        guard ml > 0 else { return }
        _ = await repo.logHydration(amountMl: ml)
        reloadTick &+= 1
    }

    private func reload() async {
        totalML = await repo.hydrationTotal(day: Repository.localDayKey(Date()))
        history = await repo.hydrationHistory(days: 7)
        entries = repo.hydrationEntries()
        if WhoopleRestyleDemo.isActive {
            if history.isEmpty { history = Self.demoHistory() }
            if entries.isEmpty { entries = Self.demoEntries() }
        }
    }

    private static func demoHistory() -> [(day: String, value: Double)] {
        let cal = Calendar.current
        return (0..<7).reversed().map { offset in
            let d = cal.date(byAdding: .day, value: -offset, to: Date()) ?? Date()
            let key = Repository.localDayKey(d)
            let ml = offset == 0
                ? Double(HydrationGoal.millilitres(fromFluidOunces: Double(WhoopleRestyleDemo.demoTotalFlOz)))
                : Double(1200 + offset * 80)
            return (key, ml)
        }
    }

    private static func demoEntries() -> [HydrationEntry] {
        let cal = Calendar.current
        let now = Date()
        func at(_ h: Int, _ m: Int) -> Date {
            cal.date(bySettingHour: h, minute: m, second: 0, of: now) ?? now
        }
        let oz = HydrationGoal.millilitres(fromFluidOunces: 1)
        return [
            HydrationEntry(amountMl: 12 * oz, loggedAt: at(8, 10)),
            HydrationEntry(amountMl: 8 * oz, loggedAt: at(10, 30)),
            HydrationEntry(amountMl: 16 * oz, loggedAt: at(12, 45)),
            HydrationEntry(amountMl: 8 * oz, loggedAt: at(15, 5)),
        ]
    }
}

#endif