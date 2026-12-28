#if os(iOS)
import SwiftUI
import StrandDesign

/// Screen 4: Sleep and Recovery with the 20 Questions rows.
struct WhoopleApexSleepView: View {
    @EnvironmentObject private var repo: Repository
    @Environment(\.colorScheme) private var scheme
    @ObservedObject private var food = FoodLogController.shared
    @StateObject private var day = WhoopleApexDayModel()
    @State private var question: WhoopleApexQuestion?

    private var q: WhoopleTwentyQuestions.Inputs { day.questions }
    private var agree: WhoopleTwentyQuestions.DeviceAgreement { WhoopleTwentyQuestions.deviceAgreement(q) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Sleep")
                        .font(.system(size: 32, weight: .bold))
                        .tracking(-0.9)
                        .foregroundStyle(WhoopleApexTheme.primary(scheme))
                    Spacer()
                    Text("Oura + Watch")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                        .padding(.horizontal, 13)
                        .padding(.vertical, 7)
                        .background(
                            Capsule()
                                .fill(scheme == .dark ? Color.white.opacity(0.10) : Color.white.opacity(0.75))
                                .overlay(Capsule().stroke(WhoopleApexTheme.cardBorder(scheme)))
                        )
                }
                hero
                VStack(spacing: 11) {
                    WhoopleApexQuestionRow(
                        title: "What does bedtime",
                        subtitle: "cost tomorrow?",
                        value: WhoopleTwentyQuestions.bedtimeCostGlyph(sleepMin: q.sleepMin)
                    ) { question = .bedtime }
                    WhoopleApexQuestionRow(
                        title: "How much recovery",
                        subtitle: "debt this week?",
                        value: q.hrv.map { "\(Int($0.rounded()))" } ?? "--",
                        unit: "ms"
                    ) { question = .recovery }
                    WhoopleApexQuestionRow(
                        title: "Did I hit deep",
                        subtitle: "sleep target?",
                        value: WhoopleDotMatrix.durationGlyph(q.deepMin)
                    ) { question = .deepSleep }
                    WhoopleApexQuestionRow(
                        title: "Do Oura & Watch",
                        subtitle: "agree?",
                        value: "\(agree.agreeCount) of 4"
                    ) { question = .agreement }
                }
                NavigationLink { WhoopSleepPlannerView() } label: {
                    linkRow("Sleep planner and wind-down")
                }
                NavigationLink { WhoopSleepDetailView() } label: {
                    linkRow("Last night detail")
                }
                NavigationLink { WhoopWorkoutsListView() } label: {
                    linkRow("Workouts and strain")
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .whoopleApexScreen()
        .whoopleApexReloadDay(day, repo: repo, food: food)
        .sheet(item: $question) { item in
            WhoopleApexQuestionHost(question: item, inputs: q, glucose: day.glucoseMgdl, onClose: { question = nil })
                .whoopleApexSheetChrome()
        }
    }

    private var hero: some View {
        WhoopleApexCard(padding: 22) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Last night")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(WhoopleApexTheme.primary(scheme))
                        Text("11:18 PM - 6:00 AM")
                            .font(.system(size: 13))
                            .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                    }
                    Spacer()
                    WhoopleHalftoneDial(size: 114, progress: min(1, (q.sleepMin ?? 0) / (8 * 60)), dark: scheme == .dark)
                }
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    WhoopleDotMatrixView(
                        text: WhoopleDotMatrix.durationGlyph(q.sleepMin),
                        dot: 5.5, gap: 2.9,
                        color: WhoopleApexTheme.primary(scheme),
                        glow: scheme == .dark ? Color(hex: "#A78BFA").opacity(0.55) : nil
                    )
                    Text("asleep")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                }
                HStack(spacing: 4) {
                    Text("Usual \(WhoopleDotMatrix.durationGlyph(q.usualSleepMin)) ·")
                        .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                    Text(aheadLabel)
                        .fontWeight(.semibold)
                        .foregroundStyle(WhoopleApexTheme.primary(scheme))
                }
                .font(.system(size: 13.5, weight: .medium))
            }
        }
    }

    private var aheadLabel: String {
        guard let sleep = q.sleepMin, let usual = q.usualSleepMin else { return "building baseline" }
        let delta = Int((sleep - usual).rounded())
        if delta >= 0 { return "+\(delta)m ahead" }
        return "\(delta)m vs usual"
    }

    private func linkRow(_ title: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(WhoopleApexTheme.primary(scheme))
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundStyle(WhoopleApexTheme.secondary(scheme))
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 18).fill(WhoopleApexTheme.card(scheme)))
    }
}
#endif
