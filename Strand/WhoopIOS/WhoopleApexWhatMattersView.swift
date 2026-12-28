#if os(iOS)
import SwiftUI
import StrandDesign

enum WhoopleApexQuestion: String, Identifiable {
    case bedtime, recovery, deepSleep, agreement
    case triggers, fasting, hydrateStand, pulseStand
    case lunchGlucose
    var id: String { rawValue }
}

/// Screen 2: What Matters Today action sheet.
struct WhoopleApexWhatMattersView: View {
    var inputs: WhoopleTwentyQuestions.Inputs
    var onClose: () -> Void
    var onSeeWhy: (WhoopleApexQuestion) -> Void

    private var dateLabel: String {
        Date.now.formatted(.dateTime.day().month(.abbreviated))
    }

    var body: some View {
        WhoopleApexModalShell(showsDial: false, onClose: onClose) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(WhoopleApexTheme.ink)
                            .frame(width: 38, height: 38)
                            .background(Circle().fill(Color.white).overlay(Circle().stroke(WhoopleApexTheme.hairline)))
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    Text("4 actions · \(dateLabel)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(WhoopleApexTheme.muted)
                }
                WhoopleApexTwoTone(primary: "What matters", secondary: "today", large: true)
                ScrollView {
                    VStack(spacing: 12) {
                        actionCard(
                            icon: "moon.fill", tint: Color(hex: "#5B3FD9"), wash: Color(hex: "#EFE9FF"),
                            title: "Be asleep by 11:30 PM",
                            why: "You averaged \(WhoopleDotMatrix.durationGlyph(inputs.usualSleepMin)) this week. Nights asleep before 11:30 PM run 48 min longer and lift HRV by +7 ms.",
                            remind: { WhoopleApexReminders.remindBedtime() },
                            whyTap: { onSeeWhy(.bedtime) }
                        )
                        actionCard(
                            icon: "fork.knife", tint: Color(hex: "#15803D"), wash: Color(hex: "#E6F7EE"),
                            title: "Keep dinner under 25g carbs · 5g sugar",
                            why: "You've had \(WhoopleFoodFormat.grams(inputs.carbsG ?? 0))g carbs and \(WhoopleFoodFormat.grams(inputs.sugarG ?? 0))g sugar today (limit 25g). Staying under keeps your 7-day low-sugar streak.",
                            remind: { WhoopleApexReminders.remindDinner() },
                            whyTap: { onSeeWhy(.lunchGlucose) }
                        )
                        actionCard(
                            icon: "figure.walk", tint: Color(hex: "#C2410C"), wash: Color(hex: "#FFF1E6"),
                            title: "Walk \(WhoopleTwentyQuestions.stepsRemaining(steps: inputs.steps).formatted()) more steps",
                            why: "\((inputs.steps ?? 0).formatted()) steps logged so far. A 20-minute post-dinner walk flattens your Dexcom curve by ~18 mg/dL.",
                            remind: { WhoopleApexReminders.remindWalk() },
                            whyTap: { onSeeWhy(.lunchGlucose) }
                        )
                        actionCard(
                            icon: "drop.fill", tint: Color(hex: "#0369A1"), wash: Color(hex: "#E6F4FF"),
                            title: "Hydrate before your first meal",
                            why: "500 ml of water on waking steadies morning pulse (+14 bpm) and lowers fasting glucose.",
                            remind: { WhoopleApexReminders.remindHydrate() },
                            whyTap: { onSeeWhy(.hydrateStand) }
                        )
                    }
                    .padding(.bottom, 20)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    private func actionCard(
        icon: String, tint: Color, wash: Color,
        title: String, why: String,
        remind: @escaping () -> Void,
        whyTap: @escaping () -> Void
    ) -> some View {
        WhoopleApexCard(padding: 16, radius: 24) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: icon)
                    .foregroundStyle(tint)
                    .frame(width: 36, height: 36)
                    .background(RoundedRectangle(cornerRadius: 12).fill(wash))
                VStack(alignment: .leading, spacing: 6) {
                    Text(title)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(WhoopleApexTheme.ink)
                    Text(why)
                        .font(.system(size: 12.8))
                        .foregroundStyle(Color(hex: "#73716B"))
                    HStack(spacing: 8) {
                        Button("Remind me", action: remind).buttonStyle(WhoopleApexBlackPill())
                        Button("See why", action: whyTap).buttonStyle(WhoopleApexGreyPill())
                    }
                    .padding(.top, 4)
                }
            }
        }
    }
}
#endif
