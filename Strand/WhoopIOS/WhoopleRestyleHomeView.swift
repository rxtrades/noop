#if os(iOS)
import SwiftUI
import StrandDesign
import StrandAnalytics
import WhoopStore
import FoodLog

/// Whoople Home (restyle v1): grainy hero, glass rings + move streak, cream insights sheet.
struct WhoopleRestyleHomeView: View {
    @EnvironmentObject private var repo: Repository
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var router: NavRouter
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scrollToTopSignal) private var scrollToTopSignal
    @Environment(\.whoopleSelectMainTab) private var whoopleSelectMainTab

    @State private var showNotifications = false
    @State private var pendingNotification: WhoopleNotificationFeed.Kind?
    @State private var visibleNotificationKinds: Set<WhoopleNotificationFeed.Kind> = []
    @ObservedObject private var notifications = WhoopleNotificationCenter.shared

    @AppStorage("noop.displayName") private var displayName = ""
    @AppStorage(UnitPrefs.effortScaleKey) private var effortScaleRaw = EffortScale.whoop.rawValue

    @ObservedObject private var food = FoodLogController.shared
    @State private var scores = WhoopleDayScores.Snapshot(
        todayRow: nil,
        sleepDay: nil,
        recoveryDay: nil,
        sleepPerf: nil,
        recovery: nil,
        strain: nil,
        steps: nil,
        sleepCarriedForward: false,
        recoveryCarriedForward: false
    )
    @State private var showSettings = false
    @State private var captureSource: FoodCaptureSource?
    @State private var showMoveBreak = false
    @State private var ringAnimationToken = 0
    @State private var homeContentReady = false
    private var effortScale: EffortScale { UnitPrefs.resolveEffortScale(effortScaleRaw) }
    private var todayKey: String { Repository.localDayKey(Repository.logicalDay(Date())) }

    private var greeting: String {
        let h = Calendar.current.component(.hour, from: Date())
        switch h {
        case 5..<12: return String(localized: "Good morning,")
        case 12..<17: return String(localized: "Good afternoon,")
        default: return String(localized: "Good evening,")
        }
    }

    private var firstName: String {
        let raw = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.isEmpty { return String(localized: "Friend") }
        return raw.split(separator: " ").first.map(String.init) ?? raw
    }

    private var profileInitial: String {
        let n = firstName.trimmingCharacters(in: .whitespaces)
        guard let c = n.first else { return "W" }
        return String(c).uppercased()
    }

    private var resolvedSleepPerf: Double? { scores.sleepPerf }
    private var resolvedRecovery: Double? { scores.recovery }
    private var resolvedStrainStored: Double? { scores.strain }

    private func strainRingFraction(for value: Double) -> Double {
        if WhoopleRestyleDemo.isActive || scores.strain == nil {
            return WhoopleStrain.fraction(whoopScale: value)
        }
        return WhoopleStrain.fraction(stored: value)
    }

    private var foodToday: [Meal] { food.meals(on: Date()) }
    private var foodTotals: Nutrients { food.totals(on: Date()) }
    @AppStorage(FoodSettingsKeys.dailyCarbTarget) private var carbTarget: Double = 150

    private var seatedInsightMinutes: Int? { WhoopleSeatedMinutes.insightMinutes() }

    private var moveStreakDays: (completed: [Bool], label: String) {
        if WhoopleRestyleDemo.isActive {
            return ([true, true, true, true, true, true, false], "6 of 7 days")
        }
        let cal = Calendar.current
        let start = cal.date(byAdding: .day, value: -6, to: Date()) ?? Date()
        let flags = (0..<7).map { _ in false }
        _ = start // real streak wiring can use move-break log later
        return (flags, "")
    }

    var body: some View {
        // One column: the sheet starts after the hero (greeting, rings, move breaks,
        // Log a meal). A safe-area-ignoring hero sibling plus a fixed upward offset
        // pulled the sheet over the meal button.
        VStack(spacing: 0) {
            heroColumn
                .layoutPriority(1)
                .zIndex(1)
            insightsSheet
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .zIndex(0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background {
            // Top only: a full ignoresSafeArea() here expands the column into the
            // tab-bar inset and hides the last insight row under the glass.
            WhoopleHeroBackground().ignoresSafeArea(edges: .top)
        }
        .background(WhoopleRestylePalette.canvasBackground(colorScheme).ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(homeContentReady ? "WhoopleRestyleHomeReady" : "WhoopleRestyleHomeLoading")
        .onAppear {
            if WhoopleRestyleDemo.isActive {
                food.reload()
                ringAnimationToken += 1
                homeContentReady = true
            }
        }
        .task {
            food.reload()
            await load()
            ringAnimationToken += 1
            homeContentReady = true
        }
        .refreshable { await repo.refresh(); await load(); ringAnimationToken += 1 }
        .foodCapture(source: $captureSource) { _ in }
        .sheet(isPresented: $showSettings) {
            NavigationStack { WhoopSettingsHubView(showsClose: true, onClose: { showSettings = false }) }
                .environment(\.whoopleRestyleActive, true)
        }
        .sheet(isPresented: $showNotifications, onDismiss: finishNotifications) {
            NavigationStack {
                WhoopleNotificationsView(visibleKinds: $visibleNotificationKinds) { kind in
                    pendingNotification = kind
                    showNotifications = false
                }
            }
            .environment(\.whoopleRestyleActive, true)
        }
        .sheet(isPresented: $showMoveBreak) {
            WhoopleMoveBreakView()
                .environment(\.whoopleRestyleActive, true)
        }
        .onChange(of: scrollToTopSignal) { _, _ in /* at-root re-tap handled by outer shell */ }
    }

    private var heroColumn: some View {
        VStack(alignment: .leading, spacing: 11) {
            topChrome
            greetingBlock
            ringsCard
            moveBreakCard
            logMealPill
        }
        .padding(.horizontal, 14)
        .padding(.top, 4)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var topChrome: some View {
        HStack(spacing: 12) {
            WhoopleMark(size: 15.5)
            Spacer()
            // Clear glass wraps the button. Interactive glass inside the label swallows the tap.
            Button { showNotifications = true } label: {
                Image(systemName: "bell")
                    .font(.system(size: 17, weight: .regular))
                    .foregroundStyle(WhoopleRestylePalette.ink)
                    .whoopleHeroGlassLegibility()
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(.plain)
            .contentShape(Circle())
            .whoopleClearGlassCircle(interactive: true)
            .overlay(alignment: .topTrailing) {
                if notificationBadge > 0 {
                    Text("\(notificationBadge)")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(WhoopleRestylePalette.ink)
                        .frame(minWidth: 16, minHeight: 16)
                        .background(Circle().fill(Color(hex: "#B2517A")))
                        .offset(x: 4, y: -4)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .accessibilityLabel("Notifications")
            .accessibilityIdentifier("Notifications")
            Button { showSettings = true } label: {
                Text(profileInitial)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(WhoopleRestylePalette.ink)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(.white))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Profile and settings")
        }
    }

    /// Same unread rows the notifications screen lists.
    private var notificationBadge: Int {
        _ = notifications.revision
        return WhoopleNotificationFeed.badgeCount(
            from: WhoopleNotificationInputs.make(center: notifications)
        )
    }

    /// Closing the list marks whatever was still on screen. A tapped row was already marked.
    private func finishNotifications() {
        notifications.markRead(
            visibleNotificationKinds,
            on: WhoopleNotificationReads.localDayKey()
        )
        visibleNotificationKinds = []
        openPendingNotification()
    }

    private func openPendingNotification() {
        guard let kind = pendingNotification else { return }
        pendingNotification = nil
        switch kind {
        case .moveBreak:
            showMoveBreak = true
        case .journal:
            router.requestedDestination = .journal
        case .wakeBackup:
            router.requestedDestination = .alarms
        }
    }

    private var greetingBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(greeting)
                .font(.system(size: 20, weight: .light))
                .foregroundStyle(.white.opacity(0.92))
            Text(firstName)
                .font(.system(size: 40, weight: .regular))
                .tracking(-0.5)
                .foregroundStyle(WhoopleRestylePalette.ink)
        }
        .padding(.top, 4)
    }

    private var ringsCard: some View {
        WhoopleGlassCard(heroEdgeHighlight: true) {
            HStack(alignment: .top, spacing: 8) {
                NavigationLink { sleepDestination } label: {
                    sleepRing
                }.buttonStyle(.plain)
                NavigationLink { recoveryDestination } label: {
                    recoveryRing
                }.buttonStyle(.plain)
                NavigationLink { strainDestination } label: {
                    strainRing
                }.buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder private var sleepRing: some View {
        if let perf = resolvedSleepPerf {
            WhoopleRestyleRingColumn(
                label: "Sleep",
                fraction: perf / 100,
                displayValue: perf,
                format: ringPercentText,
                accent: WhoopleRestylePalette.ringSleep,
                valueSuffix: "%",
                animationToken: ringAnimationToken,
                onHeroGlass: true
            )
        } else {
            emptyMetricRing(label: "Sleep", accent: WhoopleRestylePalette.ringSleep)
        }
    }

    @ViewBuilder private var recoveryRing: some View {
        if let rec = resolvedRecovery {
            WhoopleRestyleRingColumn(
                label: "Recovery",
                fraction: rec / 100,
                displayValue: rec,
                format: ringPercentText,
                accent: WhoopleRestylePalette.ringRecovery,
                valueSuffix: "%",
                animationToken: ringAnimationToken,
                onHeroGlass: true
            )
        } else {
            emptyMetricRing(label: "Recovery", accent: WhoopleRestylePalette.ringRecovery)
        }
    }

    @ViewBuilder private var strainRing: some View {
        if let strain = resolvedStrainStored {
            WhoopleRestyleRingColumn(
                label: "Strain",
                fraction: strainRingFraction(for: strain),
                displayValue: strain,
                format: strainRingFormat,
                accent: WhoopleRestylePalette.ringStrain,
                animationToken: ringAnimationToken,
                onHeroGlass: true
            )
        } else {
            emptyMetricRing(label: "Strain", accent: WhoopleRestylePalette.ringStrain)
        }
    }

    private func strainRingFormat(_ value: Double) -> String {
        if WhoopleRestyleDemo.isActive {
            return String(format: "%.1f", value)
        }
        return strainDisplayText(value)
    }

    private func emptyMetricRing(label: LocalizedStringKey, accent: Color) -> some View {
        WhoopleRestyleRingColumn(
            label: label,
            fraction: 0,
            displayValue: 0,
            format: { _ in WhoopleRestyleCopy.noData },
            accent: accent,
            valueSuffix: nil,
            onHeroGlass: true
        )
    }

    private func ringPercentText(_ value: Double) -> String {
        "\(Int(value.rounded()))"
    }

    private func strainDisplayText(_ value: Double) -> String {
        UnitFormatter.effortDisplay(value, scale: effortScale)
    }

    private var moveBreakCard: some View {
        let streak = moveStreakDays
        return WhoopleGlassCard(heroEdgeHighlight: true) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(moveBreakRangeLabel)
                        .font(WhoopType.caption(12))
                        .foregroundStyle(.white.opacity(0.9))
                    Spacer()
                    if !streak.label.isEmpty {
                        Text(streak.label)
                            .font(WhoopType.caption(12))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                }
                WhoopleMoveBreakStreakRow(
                    completed: streak.completed,
                    labels: ["T", "W", "T", "F", "S", "S", "M"],
                    homeHeroStyle: true
                )
            }
        }
    }

    private var moveBreakRangeLabel: String {
        let cal = Calendar.current
        let end = Date()
        let start = cal.date(byAdding: .day, value: -6, to: end) ?? end
        let f = DateFormatter()
        f.dateFormat = "MMM d"
        return String(localized: "Move breaks, \(f.string(from: start)) to \(f.string(from: end))")
    }

    private var logMealPill: some View {
        Button { captureSource = .camera } label: {
            HStack(spacing: 10) {
                Image(systemName: "camera")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(WhoopleRestylePalette.ink)
                    .whoopleHeroGlassLegibility()
                    .frame(width: 26, height: 26)
                    .overlay(Circle().stroke(Color.white.opacity(0.85), lineWidth: 1.5))
                Text("Log a meal")
                    .font(.system(size: 18, weight: .regular))
                    .foregroundStyle(WhoopleRestylePalette.ink)
                    .whoopleHeroGlassLegibility()
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
        }
        .buttonStyle(.plain)
        .whoopleClearGlassCapsule(interactive: true, legibilityTint: false, heroEdgeHighlight: true)
    }

    private var insightsSheet: some View {
        WhoopleCreamSheet(topPadding: 12, showsHomeLiftShadow: true) {
            ScrollView {
                VStack(alignment: .leading, spacing: WhoopleRestyleLayout.cardStackSpacing) {
                    Text("Today's insights")
                        .font(WhoopType.labelCaps())
                        .tracking(WhoopType.labelTracking)
                        .textCase(.uppercase)
                        .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))

                    Button {
                        whoopleSelectMainTab?(5)
                    } label: {
                        WhoopleInsightCard(
                            title: foodInsightTitle,
                            subtitle: foodInsightBody,
                            systemImage: "fork.knife"
                        )
                    }
                    .buttonStyle(.plain)

                    Button { showMoveBreak = true } label: {
                        WhoopleInsightCard(
                            title: "Move",
                            subtitle: moveInsightSubtitle,
                            systemImage: "figure.walk"
                        )
                    }
                    .buttonStyle(.plain)

                    if !WhoopleRestyleDemo.isActive {
                        dashboardsChip
                    }

                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.hidden)
            .whoopleScrollTabBarClearance()
        }
    }

    private var moveInsightSubtitle: LocalizedStringKey {
        if let m = seatedInsightMinutes {
            return LocalizedStringKey(
                "You have been seated for \(m) min. A short walk resets the clock."
            )
        }
        return "No move data yet today."
    }

    private var dashboardsChip: some View {
        Button {
            WhoopleInsightsNavigation.requestScroll(to: WhoopleInsightsNavigation.ringsAnchorID)
            whoopleSelectMainTab?(2)
        } label: {
            WhoopleCreamCard {
                HStack {
                    Text("Rings, dashboards and charts")
                        .font(WhoopType.cardTitle(16))
                        .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                }
            }
        }
        .buttonStyle(.plain)
        .padding(.top, WhoopleRestyleLayout.sectionHeaderTop - WhoopleRestyleLayout.cardStackSpacing)
    }

    private var foodInsightTitle: LocalizedStringKey {
        let n = WhoopleRestyleDemo.isActive ? max(foodToday.count, 3) : foodToday.count
        if n == 0 { return "Food" }
        return LocalizedStringKey("Food, \(n) \(n == 1 ? "meal" : "meals")")
    }

    private var foodInsightBody: LocalizedStringKey {
        let carbs = Int((WhoopleRestyleDemo.isActive ? WhoopleRestyleDemo.demoCarbsG : foodTotals.carbs).rounded())
        let sugar = WhoopleRestyleDemo.isActive ? WhoopleRestyleDemo.demoSugarG : foodTotals.sugar
        let sugarText = sugar >= 10 ? "\(Int(sugar.rounded()))" : String(format: "%.1f", sugar)
        if carbTarget > 0 {
            let under = carbs <= Int(carbTarget)
            return LocalizedStringKey(
                "Carbs \(carbs) g and sugar \(sugarText) g so far. \(under ? "Under" : "Over") your \(Int(carbTarget)) g carb target."
            )
        }
        return LocalizedStringKey("Carbs \(carbs) g and sugar \(sugarText) g logged today.")
    }

    @ViewBuilder private var sleepDestination: some View { WhoopSleepDetailView() }

    private var recoveryDestination: some View { WhoopRecoveryDetailView() }
    private var strainDestination: some View { WhoopStrainDetailView() }

    private func load() async {
        await repo.refresh()
        let restByDay = await WhoopleDayScores.sleepPerformanceByDay(repo: repo)
        scores = WhoopleDayScores.resolve(
            days: repo.days,
            today: repo.today,
            todayKey: todayKey,
            demo: WhoopleRestyleDemo.dayScoreDemo,
            sleepPerformanceByDay: restByDay
        )
        if WhoopleRestyleDemo.isActive, carbTarget <= 0 {
            carbTarget = 150
        }
    }
}

#endif