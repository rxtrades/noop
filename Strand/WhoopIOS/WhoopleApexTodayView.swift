#if os(iOS)
import SwiftUI
import StrandDesign
import FoodLog

/// Screens 1 and 9: Today in daytime light and evening dark.
struct WhoopleApexTodayView: View {
    @EnvironmentObject private var repo: Repository
    @Environment(\.colorScheme) private var scheme
    @Environment(\.whoopleSelectMainTab) private var selectTab
    @ObservedObject private var food = FoodLogController.shared
    @StateObject private var day = WhoopleApexDayModel()

    @State private var showSettings = false
    @State private var showShare = false
    @State private var showWhatMatters = false
    @State private var showEveningGlucose = false
    @State private var captureSource: FoodCaptureSource?
    @State private var seeWhy: WhoopleApexQuestion?

    private var evening: Bool { scheme == .dark }
    private var q: WhoopleTwentyQuestions.Inputs { day.questions }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                header
                heroCard
                if evening {
                    eveningStack
                } else {
                    daytimeStack
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .whoopleApexScreen()
        .foodCapture(source: $captureSource) { _ in }
        .whoopleApexReloadDay(day, repo: repo, food: food)
        .refreshable { await repo.refresh(); await day.reload(repo: repo, food: food) }
        .sheet(isPresented: $showSettings) {
            NavigationStack { WhoopSettingsHubView(showsClose: true, onClose: { showSettings = false }) }
                .environment(\.whoopleRestyleActive, true)
        }
        .sheet(isPresented: $showShare) {
            WhoopleApexShareCardView(inputs: q, onClose: { showShare = false })
                .whoopleApexSheetChrome()
        }
        .sheet(isPresented: $showWhatMatters) {
            WhoopleApexWhatMattersView(
                inputs: q,
                onClose: { showWhatMatters = false },
                onSeeWhy: { question in
                    showWhatMatters = false
                    seeWhy = question
                }
            )
            .whoopleApexSheetChrome()
        }
        .sheet(item: $seeWhy) { question in
            WhoopleApexQuestionHost(question: question, inputs: q, glucose: day.glucoseMgdl, onClose: { seeWhy = nil })
                .whoopleApexSheetChrome()
        }
        .sheet(isPresented: $showEveningGlucose) {
            WhoopleApexEveningGlucoseModal(inputs: q, glucose: day.glucoseMgdl, onClose: { showEveningGlucose = false })
                .whoopleApexSheetChrome()
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            Text("Today")
                .font(.system(size: 32, weight: .bold))
                .tracking(-0.9)
                .foregroundStyle(WhoopleApexTheme.primary(scheme))
            Spacer()
            if evening {
                Text("Evening · By time")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Color(hex: "#C4B5FD"))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        Capsule()
                            .fill(WhoopleApexTheme.neonViolet.opacity(0.16))
                            .overlay(Capsule().stroke(WhoopleApexTheme.neonViolet.opacity(0.35), lineWidth: 1))
                    )
            }
            HStack(spacing: 14) {
                Button { showShare = true } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 15, weight: .semibold))
                }
                Button { showSettings = true } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 15, weight: .semibold))
                }
            }
            .foregroundStyle(WhoopleApexTheme.primary(scheme))
            .padding(.horizontal, 15)
            .padding(.vertical, 9)
            .background(
                Capsule()
                    .fill(scheme == .dark ? Color.white.opacity(0.10) : Color.white.opacity(0.82))
                    .overlay(Capsule().stroke(WhoopleApexTheme.cardBorder(scheme), lineWidth: 1))
            )
        }
        .padding(.top, 4)
    }

    private var heroCard: some View {
        WhoopleApexCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top) {
                    WhoopleApexTwoTone(
                        primary: evening ? "Good evening" : greetingPrimary,
                        secondary: evening ? "winding down" : "how you slept"
                    )
                    Spacer()
                    Text(Date.now.formatted(.dateTime.day().month(.abbreviated)))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                }
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 8) {
                        WhoopleDotMatrixView(
                            text: evening
                                ? WhoopleDotMatrix.percentGlyph(q.recovery)
                                : WhoopleDotMatrix.durationGlyph(q.sleepMin),
                            color: WhoopleApexTheme.primary(scheme),
                            glow: evening ? WhoopleApexTheme.neonViolet.opacity(0.65) : nil
                        )
                        if evening {
                            HStack(spacing: 4) {
                                Text("recovery ·")
                                    .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                                Text("\(WhoopleFoodFormat.grams(q.sugarG ?? 0))g sugar today")
                                    .foregroundStyle(WhoopleApexTheme.neonAmber)
                                    .fontWeight(.semibold)
                            }
                            .font(.system(size: 13, weight: .medium))
                        } else {
                            Text("asleep, usual \(WhoopleDotMatrix.durationGlyph(q.usualSleepMin))")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                        }
                    }
                    Spacer()
                    WhoopleScanButton(dark: evening) { captureSource = .camera }
                }
                WhoopleWavyTimeline(dark: evening, activeIdx: evening ? 1 : 0)
                metricColumns
            }
        }
        .background {
            if evening {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(LinearGradient(colors: [Color(hex: "#161522"), Color(hex: "#101014")], startPoint: .top, endPoint: .bottom))
            }
        }
    }

    private var greetingPrimary: String {
        let h = Calendar.current.component(.hour, from: Date())
        if h < 12 { return "Good morning" }
        if h < 18 { return "Good afternoon" }
        return "Good evening"
    }

    private var metricColumns: some View {
        let items: [(String, String, Bool)] = [
            (WhoopleDotMatrix.durationGlyph(q.sleepMin), "Sleep", !evening),
            (q.recovery.map { "\(Int($0.rounded()))%" } ?? "--", "Recovery", evening),
            (day.glucoseMgdl.map { "\(Int($0.rounded()))" } ?? "--", "Glucose", false),
            ("\(WhoopleFoodFormat.grams(q.sugarG ?? 0))g", "Sugar", false),
        ]
        return HStack(spacing: 10) {
            ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                VStack(alignment: .leading, spacing: 6) {
                    Capsule()
                        .fill(barFill(index: idx, active: item.2))
                        .frame(height: 6)
                    Text(item.0)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(WhoopleApexTheme.primary(scheme))
                    Text(item.1)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func barFill(index: Int, active: Bool) -> AnyShapeStyle {
        if evening {
            let colors: [[Color]] = [
                [WhoopleApexTheme.neonCyan, Color(hex: "#818CF8")],
                [WhoopleApexTheme.neonViolet, WhoopleApexTheme.neonPink],
                [Color(hex: "#06B6D4"), WhoopleApexTheme.neonCyan],
                [Color(hex: "#F97316"), WhoopleApexTheme.neonAmber],
            ]
            return AnyShapeStyle(LinearGradient(colors: colors[index], startPoint: .leading, endPoint: .trailing))
        }
        return AnyShapeStyle(active ? WhoopleApexTheme.ink : Color(hex: "#E5E3DC"))
    }

    private var daytimeStack: some View {
        VStack(alignment: .leading, spacing: 12) {
            whatMattersPreview
            HStack(alignment: .top, spacing: 10) {
                Button { captureSource = .camera } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Log a meal")
                                .font(.system(size: 15, weight: .bold))
                            Spacer()
                            Image(systemName: "camera")
                                .font(.system(size: 12, weight: .semibold))
                                .frame(width: 28, height: 28)
                                .background(Circle().fill(Color.white.opacity(0.14)))
                        }
                        Text("Photo scan · carbs & sugar")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Color(hex: "#A1A1AA"))
                    }
                    .foregroundStyle(.white)
                    .padding(16)
                    .frame(maxWidth: .infinity, minHeight: 88, alignment: .topLeading)
                    .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(WhoopleApexTheme.ink))
                }
                .buttonStyle(.plain)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Sugar · limit 25g")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(WhoopleApexTheme.muted)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(WhoopleFoodFormat.grams(q.sugarG ?? 0))
                            .font(.system(size: 25, weight: .bold))
                        Text("g")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(WhoopleApexTheme.muted)
                        Text("● \(WhoopleFoodFormat.grams(WhoopleFoodFormat.sugarLeft(consumed: q.sugarG ?? 0)))g left")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(WhoopleApexTheme.success)
                    }
                    .foregroundStyle(WhoopleApexTheme.ink)
                }
                .padding(16)
                .frame(maxWidth: .infinity, minHeight: 88, alignment: .topLeading)
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(Color.white)
                        .overlay(RoundedRectangle(cornerRadius: 22).stroke(WhoopleApexTheme.hairline, lineWidth: 1))
                )
            }
            HStack(spacing: 9) {
                miniTile("Recovery", q.recovery.map { "\(Int($0.rounded()))%" } ?? "--")
                miniTile("Strain", q.strain.map { String(format: "%.1f", $0) } ?? "--")
                miniTile("Glucose", day.glucoseMgdl.map { "\(Int($0.rounded()))" } ?? "--")
                miniTile("Steps", q.steps.map { $0.formatted() } ?? "--")
            }
        }
    }

    private var whatMattersPreview: some View {
        WhoopleApexCard(padding: 16, radius: 22) {
            VStack(alignment: .leading, spacing: 10) {
                Button { showWhatMatters = true } label: {
                    HStack {
                        (Text("What matters ").fontWeight(.semibold) + Text("today").foregroundColor(WhoopleApexTheme.muted))
                            .font(.system(size: 17))
                            .foregroundStyle(WhoopleApexTheme.ink)
                        Spacer()
                        Text("1 of 4")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(WhoopleApexTheme.muted)
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 10, weight: .semibold))
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(WhoopleApexTheme.stone))
                    }
                }
                .buttonStyle(.plain)
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "moon.fill")
                        .foregroundStyle(Color(hex: "#5B3FD9"))
                        .frame(width: 32, height: 32)
                        .background(RoundedRectangle(cornerRadius: 11).fill(Color(hex: "#EFE9FF")))
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Be asleep by 11:30 PM")
                            .font(.system(size: 16, weight: .bold))
                        Text("You slept \(WhoopleDotMatrix.durationGlyph(q.sleepMin)) last night. Before 11:30 PM keeps recovery above 80%.")
                            .font(.system(size: 13))
                            .foregroundStyle(Color(hex: "#7D7B75"))
                        HStack(spacing: 8) {
                            Button("Remind me") { WhoopleApexReminders.remindBedtime() }
                                .buttonStyle(WhoopleApexBlackPill())
                            Button("See why") { seeWhy = .bedtime }
                                .buttonStyle(WhoopleApexGreyPill())
                        }
                        .padding(.top, 6)
                    }
                }
            }
        }
    }

    private var eveningStack: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button { captureSource = .camera } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Log dinner")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                        Text("\(WhoopleFoodFormat.grams(WhoopleFoodFormat.sugarLeft(consumed: q.sugarG ?? 0)))g sugar budget left · keep under 25g carbs")
                            .font(.system(size: 12.5))
                            .foregroundStyle(Color(hex: "#A1A1AA"))
                    }
                    Spacer()
                    Label("Snap", systemImage: "camera")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(WhoopleApexTheme.ink)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Color.white))
                }
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(LinearGradient(colors: [WhoopleApexTheme.neonAmber.opacity(0.14), Color(hex: "#121216")], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(RoundedRectangle(cornerRadius: 22).stroke(WhoopleApexTheme.neonAmber.opacity(0.28), lineWidth: 1))
                )
            }
            .buttonStyle(.plain)

            HStack(spacing: 12) {
                Button { showEveningGlucose = true } label: {
                    eveningTile(title: "Glucose", subtitle: "Dexcom G7 · steady", value: day.glucoseMgdl.map { "\(Int($0.rounded()))" } ?? "--", unit: "mg/dL", tint: WhoopleApexTheme.neonCyan)
                }
                .buttonStyle(.plain)
                eveningTile(title: "Sleep target", subtitle: "in 2h 15m", value: "11:30 PM", unit: nil, tint: Color(hex: "#C084FC"))
            }
            HStack(spacing: 10) {
                eveningStat("Low-sugar streak", "7 days", WhoopleApexTheme.neonGreen)
                eveningStat("Steps today", (q.steps ?? 0).formatted(), .white)
            }
        }
    }

    private func miniTile(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(WhoopleApexTheme.muted)
            Text(value)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(WhoopleApexTheme.ink)
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white)
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(WhoopleApexTheme.hairline, lineWidth: 1))
        )
    }

    private func eveningTile(title: String, subtitle: String, value: String, unit: String?, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
            Text(subtitle).font(.system(size: 12, weight: .medium)).foregroundStyle(tint)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value).font(.system(size: 28, weight: .bold)).foregroundStyle(.white)
                if let unit {
                    Text(unit).font(.system(size: 13)).foregroundStyle(WhoopleApexTheme.secondary(scheme))
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(WhoopleApexTheme.cardDark)
                .overlay(RoundedRectangle(cornerRadius: 22).stroke(tint.opacity(0.26), lineWidth: 1))
        )
    }

    private func eveningStat(_ label: String, _ value: String, _ tint: Color) -> some View {
        HStack {
            Text(label).font(.system(size: 13, weight: .semibold)).foregroundStyle(WhoopleApexTheme.secondary(scheme))
            Spacer()
            Text(value).font(.system(size: 16, weight: .bold)).foregroundStyle(tint)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 18).fill(WhoopleApexTheme.cardDark))
    }
}

struct WhoopleApexBlackPill: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 15)
            .padding(.vertical, 8)
            .background(Capsule().fill(WhoopleApexTheme.ink.opacity(configuration.isPressed ? 0.8 : 1)))
    }
}

struct WhoopleApexGreyPill: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Color(hex: "#3A3936"))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Capsule().fill(WhoopleApexTheme.stone))
    }
}
#endif
