#if os(iOS)
import SwiftUI
import StrandDesign

struct WhoopleApexQuestionHost: View {
    var question: WhoopleApexQuestion
    var inputs: WhoopleTwentyQuestions.Inputs
    var glucose: Double?
    var onClose: () -> Void

    var body: some View {
        switch question {
        case .recovery:
            WhoopleApexRecoveryModal(inputs: inputs, onClose: onClose)
        case .bedtime:
            WhoopleApexBedtimeModal(inputs: inputs, onClose: onClose)
        case .agreement:
            WhoopleApexAgreementModal(inputs: inputs, onClose: onClose)
        case .deepSleep:
            WhoopleApexSimpleQuestionModal(
                kicker: "Question 11 · Sleep",
                primary: "Deep",
                secondary: "Sleep",
                glyph: WhoopleDotMatrix.durationGlyph(inputs.deepMin),
                unit: "asleep in deep",
                explanation: "Deep sleep last night was \(WhoopleDotMatrix.durationGlyph(inputs.deepMin)). The target is about 1h 20m for a full recovery night.",
                onClose: onClose
            )
        case .triggers:
            WhoopleApexSimpleQuestionModal(
                kicker: "Question 01 · Health",
                primary: "Triggers",
                secondary: "Stacked",
                glyph: "\(WhoopleTwentyQuestions.triggers(inputs).stacked)/3",
                unit: "triggers stacked today",
                explanation: WhoopleTwentyQuestions.triggers(inputs).shortSleep
                    ? "Short sleep is the stacked trigger this morning. Late meal and high fasting stayed clear."
                    : "No morning triggers stacked today.",
                onClose: onClose
            )
        case .fasting:
            WhoopleApexSimpleQuestionModal(
                kicker: "Question 02 · Health",
                primary: "Fasting",
                secondary: "Glucose",
                glyph: glucose.map { "\(Int($0.rounded()))" } ?? "--",
                unit: "mg/dL",
                explanation: WhoopleTwentyQuestions.fastingUnder110(glucose)
                    ? "Fasting glucose stayed under 110 mg/dL."
                    : "Fasting glucose is at or above 110 mg/dL.",
                onClose: onClose
            )
        case .hydrateStand:
            WhoopleApexSimpleQuestionModal(
                kicker: "Question 03 · Health",
                primary: "Hydration",
                secondary: "Before standing",
                glyph: "\(inputs.drankBeforeStandingDays ?? 5)/\(inputs.standingDays ?? 7)",
                unit: "mornings hydrated first",
                explanation: "Drinking water before standing keeps the morning pulse rise smaller.",
                onClose: onClose
            )
        case .pulseStand:
            WhoopleApexSimpleQuestionModal(
                kicker: "Question 05 · Health",
                primary: "Standing",
                secondary: "Pulse",
                glyph: "+\(Int((inputs.standingPulseDelta ?? 14).rounded()))",
                unit: "bpm",
                explanation: "Pulse rose \(Int((inputs.standingPulseDelta ?? 14).rounded())) bpm on standing. Hydration on waking keeps that jump smaller.",
                onClose: onClose
            )
        case .lunchGlucose:
            WhoopleApexEveningGlucoseModal(inputs: inputs, glucose: glucose, onClose: onClose)
        }
    }
}

struct WhoopleApexRecoveryModal: View {
    @Environment(\.colorScheme) private var scheme
    var inputs: WhoopleTwentyQuestions.Inputs
    var onClose: () -> Void

    var body: some View {
        WhoopleApexModalShell(onClose: onClose) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    modalHeader(kicker: "Question 04 · Recovery", onClose: onClose)
                    WhoopleApexTwoTone(primary: "Overnight", secondary: "Recovery", large: true)
                    WhoopleApexCard {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                WhoopleApexTwoTone(primary: "Sleeping HRV", secondary: "heart rate variability")
                                Spacer()
                                Text("5 weeks").font(.system(size: 12.5, weight: .medium)).foregroundStyle(WhoopleApexTheme.secondary(scheme))
                            }
                            HStack(alignment: .firstTextBaseline) {
                                WhoopleDotMatrixView(text: inputs.hrv.map { "\(Int($0.rounded()))" } ?? "--", dot: 5.8, gap: 3.0, charGap: 11, color: WhoopleApexTheme.primary(scheme))
                                Text("ms").font(.system(size: 16, weight: .semibold)).foregroundStyle(WhoopleApexTheme.secondary(scheme))
                                Spacer()
                                Text("from \(Int((inputs.usualHrv ?? 54).rounded()))")
                                    .font(.system(size: 24, weight: .medium))
                                    .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                            }
                            WhoopleDottedCurve(values: [54, 56, 51, 52, inputs.hrv ?? 48], dark: scheme == .dark)
                            HStack {
                                weekPill("W1 · 54", active: false)
                                weekPill("W2 · 56", active: false)
                                weekPill("W3 · 51", active: false)
                                weekPill("W4 · 52", active: false)
                                weekPill("Now · \(Int((inputs.hrv ?? 48).rounded()))", active: true)
                            }
                        }
                    }
                    HStack(spacing: 12) {
                        mini("Your usual", "range", "46-56", "ms", stone: false)
                        mini("Latest", "night", "In", "range", stone: true)
                    }
                    Text("Sleeping HRV from Oura + Apple Watch, averaged by week. Still inside your usual 46-56 ms band, but trending 6 ms below your 5-week peak.")
                        .font(.system(size: 13.5))
                        .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
            }
        }
    }

    private func weekPill(_ text: String, active: Bool) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(active ? WhoopleApexTheme.coral : WhoopleApexTheme.ink))
            .frame(maxWidth: .infinity)
    }
}

struct WhoopleApexBedtimeModal: View {
    @Environment(\.colorScheme) private var scheme
    var inputs: WhoopleTwentyQuestions.Inputs
    var onClose: () -> Void
    @State private var saved = false

    var body: some View {
        WhoopleApexModalShell(showsDial: false, onClose: onClose) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    modalHeader(kicker: "Question 08 · Sleep", onClose: onClose)
                    WhoopleApexTwoTone(primary: "Bedtime", secondary: "Cost", large: true)
                    WhoopleApexCard {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                WhoopleApexTwoTone(primary: "Asleep", secondary: "After 1:00 AM")
                                Spacer()
                                Text("Oura + Watch")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(WhoopleApexTheme.muted)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(Capsule().fill(Color(hex: "#F3F1EC")))
                            }
                            Text("Sleep lost")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(WhoopleApexTheme.muted)
                            WhoopleDotMatrixView(
                                text: WhoopleTwentyQuestions.bedtimeCostGlyph(sleepMin: inputs.sleepMin),
                                mutedChars: "h",
                                color: WhoopleApexTheme.primary(scheme)
                            )
                            HStack {
                                VStack(alignment: .leading) {
                                    Text("Asleep before 11:30 PM").font(.system(size: 12)).foregroundStyle(WhoopleApexTheme.muted)
                                    Text("7h08").font(.system(size: 22, weight: .bold))
                                }
                                Spacer()
                                VStack(alignment: .trailing) {
                                    Text("Asleep after 1:00 AM").font(.system(size: 12)).foregroundStyle(WhoopleApexTheme.muted)
                                    Text("5h20").font(.system(size: 22, weight: .bold)).foregroundStyle(WhoopleApexTheme.muted)
                                }
                            }
                            WhoopleBedtimeRuler(pinFraction: 0.32)
                        }
                    }
                    HStack(spacing: 12) {
                        mini("Recovery,", "Before 11:30 PM", "\(WhoopleTwentyQuestions.recoveryIfEarlyBed(inputs.recovery))", "%", stone: false)
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Recovery,").font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                            Text("After 1:00 AM").font(.system(size: 14, weight: .medium)).foregroundStyle(Color(hex: "#9A9891"))
                            HStack(alignment: .firstTextBaseline, spacing: 2) {
                                Text("\(WhoopleTwentyQuestions.recoveryIfLateBed(inputs.recovery))")
                                    .font(.system(size: 30, weight: .bold))
                                Text("%").font(.system(size: 13)).foregroundStyle(Color(hex: "#9A9891"))
                            }
                            .foregroundStyle(.white)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 22).fill(WhoopleApexTheme.ink))
                    }
                    Text("Go to sleep after 1:00 AM and you lose 1h48. Next-day recovery drops from 86% to 64%.")
                        .font(.system(size: 13.5))
                        .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                    Button {
                        WhoopleApexReminders.setWindDownEleven()
                        saved = true
                    } label: {
                        Text(saved ? "Wind-down set for 11:00 PM" : "Set 11:00 PM wind-down")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(Capsule().fill(WhoopleApexTheme.ink))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
        }
    }
}

struct WhoopleApexAgreementModal: View {
    @Environment(\.colorScheme) private var scheme
    var inputs: WhoopleTwentyQuestions.Inputs
    var onClose: () -> Void

    private var agree: WhoopleTwentyQuestions.DeviceAgreement { WhoopleTwentyQuestions.deviceAgreement(inputs) }

    var body: some View {
        WhoopleApexModalShell(onClose: onClose) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    modalHeader(kicker: "Question 16 · Insights", onClose: onClose)
                    WhoopleApexTwoTone(primary: "Device", secondary: "Agreement", large: true)
                    WhoopleApexCard {
                        VStack(alignment: .leading, spacing: 16) {
                            HStack {
                                WhoopleApexTwoTone(primary: "Oura · Apple Health", secondary: "& Dexcom G7")
                                Spacer()
                                Text("3 synced")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(Color(hex: "#15803D"))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(Capsule().fill(WhoopleApexTheme.successSoft))
                            }
                            HStack {
                                VStack(alignment: .leading, spacing: 8) {
                                    WhoopleDotMatrixView(text: "\(agree.agreeCount) of 4", mutedChars: "of", color: WhoopleApexTheme.primary(scheme))
                                    Text("measures agree")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                                }
                                Spacer()
                                WhoopleAgreementPie(agree: agree.agreeCount)
                            }
                            VStack(spacing: 14) {
                                agreeRow("Sleep", agree.sleepDetail, agree.sleepAgrees)
                                agreeRow("Recovery (HRV)", agree.hrvDetail, agree.hrvAgrees)
                                agreeRow("Steps", agree.stepsDetail, agree.stepsAgree)
                                agreeRow("Deep Sleep", agree.deepDetail, agree.deepAgrees)
                            }
                        }
                    }
                    HStack(spacing: 12) {
                        mini("Dexcom G7", "Glucose sync", "99.4", "%", stone: false)
                        mini("Sleep Match,", "Night by night", "0.91", nil, stone: true)
                    }
                    Text("Sleep, HRV and steps line up across Oura Ring and Apple Health. Deep sleep diverges: 72 min on Oura, 41 min on Watch.")
                        .font(.system(size: 13.5))
                        .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
            }
        }
    }

    private func agreeRow(_ name: String, _ detail: String, _ ok: Bool) -> some View {
        HStack {
            Circle().fill(ok ? WhoopleApexTheme.ink : WhoopleApexTheme.coral).frame(width: 16, height: 16)
            Text(name).font(.system(size: 15.5, weight: .semibold)).foregroundStyle(WhoopleApexTheme.primary(scheme))
            Spacer()
            Text(detail)
                .font(.system(size: 14, weight: ok ? .medium : .bold))
                .foregroundStyle(ok ? WhoopleApexTheme.secondary(scheme) : WhoopleApexTheme.coral)
        }
    }
}

struct WhoopleApexEveningGlucoseModal: View {
    var inputs: WhoopleTwentyQuestions.Inputs
    var glucose: Double?
    var onClose: () -> Void

    var body: some View {
        WhoopleApexModalShell(onClose: onClose) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        closeButton(onClose)
                        Spacer()
                        Text("7-day low-sugar streak")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Color(hex: "#F9A8D4"))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(
                                Capsule()
                                    .fill(LinearGradient(colors: [WhoopleApexTheme.neonPink.opacity(0.22), WhoopleApexTheme.neonViolet.opacity(0.22)], startPoint: .leading, endPoint: .trailing))
                                    .overlay(Capsule().stroke(WhoopleApexTheme.neonPink.opacity(0.45)))
                            )
                    }
                    WhoopleApexTwoTone(primary: "Evening", secondary: "Glucose & Recovery", large: true)
                    WhoopleApexCard {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                WhoopleApexTwoTone(primary: "Post-dinner", secondary: "Dexcom G7 · live")
                                Spacer()
                                Text("+11 peak")
                                    .font(.system(size: 12.5, weight: .bold))
                                    .foregroundStyle(Color(hex: "#F472B6"))
                            }
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                WhoopleDotMatrixView(
                                    text: glucose.map { "\(Int($0.rounded()))" } ?? "102",
                                    color: .white,
                                    glow: WhoopleApexTheme.neonPink.opacity(0.55)
                                )
                                Text("mg/dL").font(.system(size: 15, weight: .semibold)).foregroundStyle(Color(hex: "#9A9BA6"))
                            }
                            Text("steady after dinner · usual 118")
                                .font(.system(size: 13))
                                .foregroundStyle(Color(hex: "#9A9BA6"))
                            WhoopleDottedCurve(values: [118, 124, 116, 108, glucose ?? 102], dark: true, neon: true)
                            HStack {
                                Text("6 PM"); Spacer(); Text("7:30 PM"); Spacer()
                                Text("Now").foregroundStyle(Color(hex: "#F9A8D4")).fontWeight(.bold)
                            }
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Color(hex: "#7C7D87"))
                        }
                    }
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Dinner").font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                            Text("Carbs · Sugar").font(.system(size: 14)).foregroundStyle(WhoopleApexTheme.muted)
                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                Text("\(WhoopleFoodFormat.grams(inputs.carbsG ?? 0))g").font(.system(size: 26, weight: .bold)).foregroundStyle(.white)
                                Text("· \(WhoopleFoodFormat.grams(inputs.sugarG ?? 0))g sugar").font(.system(size: 13, weight: .bold)).foregroundStyle(WhoopleApexTheme.neonAmber)
                            }
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 22).fill(WhoopleApexTheme.cardDark))
                        miniDark("Time in", "Target range", "94", "%", tint: WhoopleApexTheme.neonGreen)
                    }
                    Text("Low-sugar dinner and your evening walk kept glucose flat at \(Int((glucose ?? 102).rounded())) mg/dL, priming overnight HRV recovery for 84%+ tomorrow.")
                        .font(.system(size: 13.5))
                        .foregroundStyle(Color(hex: "#8E8E98"))
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
            }
        }
        .preferredColorScheme(.dark)
    }
}

struct WhoopleApexSimpleQuestionModal: View {
    @Environment(\.colorScheme) private var scheme
    var kicker: String
    var primary: String
    var secondary: String
    var glyph: String
    var unit: String
    var explanation: String
    var onClose: () -> Void

    var body: some View {
        WhoopleApexModalShell(onClose: onClose) {
            VStack(alignment: .leading, spacing: 16) {
                modalHeader(kicker: kicker, onClose: onClose)
                WhoopleApexTwoTone(primary: primary, secondary: secondary, large: true)
                WhoopleApexCard {
                    VStack(alignment: .leading, spacing: 10) {
                        WhoopleDotMatrixView(text: glyph, color: WhoopleApexTheme.primary(scheme), mutedChars: "/")
                        Text(unit)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                    }
                }
                Text(explanation)
                    .font(.system(size: 13.5))
                    .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                Spacer()
            }
            .padding(.horizontal, 20)
        }
    }
}

private func modalHeader(kicker: String, onClose: @escaping () -> Void) -> some View {
    HStack {
        closeButton(onClose)
        Spacer()
        Text(kicker)
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(WhoopleApexTheme.muted)
    }
}

private func closeButton(_ onClose: @escaping () -> Void) -> some View {
    Button(action: onClose) {
        Image(systemName: "xmark")
            .font(.system(size: 14, weight: .semibold))
            .frame(width: 38, height: 38)
            .background(Circle().fill(Color.white).overlay(Circle().stroke(WhoopleApexTheme.hairline)))
    }
    .buttonStyle(.plain)
}

private func mini(_ a: String, _ b: String, _ value: String, _ unit: String?, stone: Bool) -> some View {
    VStack(alignment: .leading, spacing: 8) {
        Text(a).font(.system(size: 14, weight: .semibold))
        Text(b).font(.system(size: 14, weight: .medium)).foregroundStyle(WhoopleApexTheme.muted)
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(value).font(.system(size: 30, weight: .bold))
            if let unit { Text(unit).font(.system(size: 13, weight: .medium)).foregroundStyle(WhoopleApexTheme.muted) }
        }
    }
    .padding(16)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 22).fill(stone ? WhoopleApexTheme.stoneTile : Color.white))
}

private func miniDark(_ a: String, _ b: String, _ value: String, _ unit: String, tint: Color) -> some View {
    VStack(alignment: .leading, spacing: 8) {
        Text(a).font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
        Text(b).font(.system(size: 14)).foregroundStyle(WhoopleApexTheme.muted)
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(value).font(.system(size: 30, weight: .bold)).foregroundStyle(tint)
            Text(unit).font(.system(size: 13)).foregroundStyle(WhoopleApexTheme.muted)
        }
    }
    .padding(16)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 22).fill(WhoopleApexTheme.cardDark))
}
#endif
