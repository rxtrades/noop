#if os(iOS)
import SwiftUI
import StrandDesign

/// Screen 5: Triggers and Health tab.
struct WhoopleApexHealthView: View {
    @EnvironmentObject private var repo: Repository
    @Environment(\.colorScheme) private var scheme
    @ObservedObject private var food = FoodLogController.shared
    @StateObject private var day = WhoopleApexDayModel()
    @State private var question: WhoopleApexQuestion?

    private var q: WhoopleTwentyQuestions.Inputs { day.questions }
    private var triggers: WhoopleTwentyQuestions.TriggerState { WhoopleTwentyQuestions.triggers(q) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Health")
                        .font(.system(size: 32, weight: .bold))
                        .tracking(-0.9)
                        .foregroundStyle(WhoopleApexTheme.primary(scheme))
                    Spacer()
                    Text("Dexcom · Oura")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                        .padding(.horizontal, 13)
                        .padding(.vertical, 7)
                        .background(
                            Capsule()
                                .fill(scheme == .dark ? Color.white.opacity(0.10) : Color.white.opacity(0.78))
                                .overlay(Capsule().stroke(WhoopleApexTheme.cardBorder(scheme)))
                        )
                }
                morningCheck
                VStack(spacing: 11) {
                    WhoopleApexQuestionRow(title: "How many triggers", subtitle: "did I stack?", value: "\(triggers.stacked) / 3") { question = .triggers }
                    WhoopleApexQuestionRow(
                        title: "Was fasting glucose",
                        subtitle: "under 110?",
                        value: q.glucoseMgdl.map { "\(Int($0.rounded()))" } ?? "--",
                        unit: "mg/dL"
                    ) { question = .fasting }
                    WhoopleApexQuestionRow(
                        title: "Did I drink before",
                        subtitle: "standing up?",
                        value: "\(q.drankBeforeStandingDays ?? 5) of \(q.standingDays ?? 7)"
                    ) { question = .hydrateStand }
                    WhoopleApexQuestionRow(
                        title: "What does my pulse",
                        subtitle: "do standing up?",
                        value: "+\(Int((q.standingPulseDelta ?? 14).rounded()))",
                        unit: "bpm"
                    ) { question = .pulseStand }
                }
                NavigationLink { WhoopleHealthMetricsView() } label: { healthLink("Health metrics") }
                    .buttonStyle(.plain)
                NavigationLink { WhoopStressMonitorView() } label: { healthLink("Stress monitor") }
                    .buttonStyle(.plain)
                NavigationLink { WhoopleHydrationShell() } label: { healthLink("Hydration and caffeine") }
                    .buttonStyle(.plain)
                NavigationLink { WhoopleMoveBreakView() } label: { healthLink("Move breaks") }
                    .buttonStyle(.plain)
                NavigationLink { WhoopDevicesView() } label: { healthLink("Devices and sync") }
                    .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .foregroundStyle(WhoopleApexTheme.primary(scheme))
        .whoopleApexScreen()
        .whoopleApexReloadDay(day, repo: repo, food: food)
        .sheet(item: $question) { item in
            WhoopleApexQuestionHost(question: item, inputs: q, glucose: day.glucoseMgdl, onClose: { question = nil })
                .whoopleApexSheetChrome()
        }
    }

    private var morningCheck: some View {
        WhoopleApexCard(padding: 20) {
            VStack(alignment: .leading, spacing: 18) {
                Text("Morning check, \(Date.now.formatted(.dateTime.day().month(.abbreviated)))")
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                HStack {
                    triggerCol("Short sleep", active: triggers.shortSleep)
                    triggerCol("Late meal", active: triggers.lateMeal)
                    triggerCol("High fasting", active: triggers.highFasting)
                }
                HStack(alignment: .firstTextBaseline, spacing: 14) {
                    WhoopleDotMatrixView(
                        text: "\(triggers.stacked)/3",
                        dot: 5.0, gap: 2.6, charGap: 9,
                        color: WhoopleApexTheme.primary(scheme),
                        mutedChars: "/",
                        mutedColor: WhoopleApexTheme.secondary(scheme),
                        glow: scheme == .dark ? WhoopleApexTheme.neonPink.opacity(0.5) : nil
                    )
                    Text("triggers stacked today")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                }
            }
        }
    }

    private func triggerCol(_ label: String, active: Bool) -> some View {
        VStack(spacing: 9) {
            WhoopleTriggerCircle(active: active, dark: scheme == .dark)
            Text(label)
                .font(.system(size: 13, weight: active ? .semibold : .medium))
                .foregroundStyle(active ? WhoopleApexTheme.primary(scheme) : WhoopleApexTheme.secondary(scheme))
        }
        .frame(maxWidth: .infinity)
    }

    private func healthLink(_ title: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(WhoopleApexTheme.primary(scheme))
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundStyle(WhoopleApexTheme.secondary(scheme))
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(WhoopleApexTheme.card(scheme))
                .overlay(
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(WhoopleApexTheme.cardBorder(scheme), lineWidth: 1)
                )
        )
    }
}
#endif
