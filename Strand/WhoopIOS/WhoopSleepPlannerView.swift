#if os(iOS)
import SwiftUI
import StrandDesign
import StrandAnalytics
import WhoopStore

/// Whoople Sleep: tonight's plan (need, debt, bedtime, wind-down), the last two weeks against need,
/// and links to last night's detail and the Smart Alarm that owns wake time and need.
struct WhoopSleepPlannerView: View {
    @EnvironmentObject private var repo: Repository
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.whoopleRestyleActive) private var whoopleRestyleActive
    @State private var plan: WhoopleSleepPlan?
    @State private var nights: [SleepDebtNight] = []

    private var wakeMinutes: Int {
        let cal = Calendar.current
        let tomorrow = cal.date(byAdding: .day, value: 1, to: Date()) ?? Date()
        return WindDownNudge.wakeMinutes(forWeekday: cal.component(.weekday, from: tomorrow))
    }

    var body: some View {
        Group {
            if whoopleRestyleActive {
                WhooplePushPageShell(contextLine: "SLEEP") { plannerContent }
            } else {
                ScrollView { plannerContent }
                    .whoopPageBackground()
                    .navigationTitle("Sleep")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbarColorScheme(.dark, for: .navigationBar)
            }
        }
        .task(id: repo.refreshSeq) {
            plan = WhoopleSleepPlanProvider.plan(repo: repo)
            let series = repo.days.map { (day: $0.day, totalSleepMin: $0.totalSleepMin) }
            nights = Array(SleepDebt.ledger(series: series, needHours: Double(WindDownNudge.sleepNeedMinutes) / 60).nights.suffix(14))
        }
    }

    private var plannerContent: some View {
        VStack(spacing: 16) {
            planCard
            debtCard
            NavigationLink { WhoopSleepDetailView() } label: {
                linkRow("moon.fill", "Last night's sleep", "Performance, stages and what shaped it")
            }
            .buttonStyle(.plain)
            NavigationLink { SmartAlarmView() } label: {
                linkRow("alarm", "Smart Alarm", "Wake time, sleep need and wind-down reminder")
            }
            .buttonStyle(.plain)
        }
        .padding(whoopleRestyleActive ? 0 : WhoopIOSDesign.pageMargin)
        .padding(.bottom, whoopleRestyleActive ? 8 : 40)
    }

    @ViewBuilder private var planCard: some View {
        WhoopCard(raised: true) {
            if let plan {
                VStack(alignment: .leading, spacing: 14) {
                    Text("TONIGHT'S PLAN").font(WhoopType.rowCaps(12)).tracking(0.8)
                        .foregroundStyle(WhoopIOSDesign.inkSecondary(colorScheme, whoople: whoopleRestyleActive))
                    HStack(alignment: .top) {
                        big("GO TO BED", WhoopleSleepPlanner.clockLabel(minutes: plan.targetBedtimeMin))
                        big("WAKE", WhoopleSleepPlanner.clockLabel(minutes: wakeMinutes))
                    }
                    HStack(alignment: .top) {
                        big("SLEEP NEED", WhoopleSleepPlanner.durationLabel(minutes: plan.needMin), size: 20)
                        big("WIND DOWN", WhoopleSleepPlanner.clockLabel(minutes: plan.windDownMin), size: 20)
                        big("SLEEP DEBT", plan.hasEnoughData ? (plan.isDebt ? WhoopleSleepPlanner.durationLabel(minutes: plan.debtMin) : "None") : WhoopleRestyleCopy.noData, size: 20)
                    }
                    Text(plan.hasEnoughData
                         ? (plan.isDebt ? "Bedtime includes about half of your debt, capped at one extra hour. The rest is paid back the next night."
                                        : "No meaningful debt. Bedtime covers your usual need.")
                         : "Needs three nights of sleep before debt can be worked out. Bedtime uses your base need.")
                        .font(WhoopType.caption(12))
                        .foregroundStyle(WhoopIOSDesign.inkSecondary(colorScheme, whoople: whoopleRestyleActive))
                }
            } else {
                Text("Planning…").font(WhoopType.body(14))
                    .foregroundStyle(WhoopIOSDesign.inkSecondary(colorScheme, whoople: whoopleRestyleActive))
            }
        }
    }

    private func big(_ title: String, _ value: String, size: CGFloat = 28) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(WhoopType.caption(10)).tracking(0.8)
                .foregroundStyle(WhoopIOSDesign.inkSecondary(colorScheme, whoople: whoopleRestyleActive))
            Text(value).font(WhoopType.metric(size))
                .foregroundStyle(WhoopIOSDesign.inkValue(colorScheme, whoople: whoopleRestyleActive))
                .monospacedDigit()
                .minimumScaleFactor(0.7).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var debtCard: some View {
        WhoopCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("LAST 14 NIGHTS VS NEED").font(WhoopType.rowCaps(12)).tracking(0.8)
                    .foregroundStyle(WhoopIOSDesign.inkSecondary(colorScheme, whoople: whoopleRestyleActive))
                if nights.isEmpty {
                    Text("No sleep recorded yet.").font(WhoopType.body(14))
                        .foregroundStyle(WhoopIOSDesign.inkBody(colorScheme, whoople: whoopleRestyleActive))
                } else {
                    let need = Double(WindDownNudge.sleepNeedMinutes)
                    let top = max(need * 1.25, nights.map(\.sleptMin).max() ?? need)
                    ZStack(alignment: .bottom) {
                        HStack(alignment: .bottom, spacing: 4) {
                            ForEach(nights, id: \.day) { n in
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .fill(n.sleptMin >= need ? WhoopIOSDesign.sleepBlue : WhoopIOSDesign.recoveryYellow)
                                    .frame(height: max(4, CGFloat(n.sleptMin / top) * 110))
                                    .frame(maxWidth: .infinity)
                            }
                        }
                        Rectangle().fill(Color.white.opacity(0.5)).frame(height: 1)
                            .offset(y: -CGFloat(need / top) * 110 + 0.5)
                    }
                    .frame(height: 110, alignment: .bottom)
                    HStack {
                        Text("Need line = \(WhoopleSleepPlanner.durationLabel(minutes: need))")
                        Spacer()
                        Text("Yellow = short night")
                    }
                    .font(WhoopType.caption(11))
                    .foregroundStyle(WhoopIOSDesign.inkTertiary(colorScheme, whoople: whoopleRestyleActive))
                }
            }
        }
    }

    private func linkRow(_ icon: String, _ title: String, _ detail: String) -> some View {
        WhoopCard {
            HStack(spacing: 12) {
                Image(systemName: icon).frame(width: 28).foregroundStyle(WhoopIOSDesign.sleepBlue)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(WhoopType.cardTitle(16))
                        .foregroundStyle(WhoopIOSDesign.inkValue(colorScheme, whoople: whoopleRestyleActive))
                    Text(detail).font(WhoopType.caption(12))
                        .foregroundStyle(WhoopIOSDesign.inkSecondary(colorScheme, whoople: whoopleRestyleActive))
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(WhoopIOSDesign.inkTertiary(colorScheme, whoople: whoopleRestyleActive))
            }
        }
    }
}
#endif
