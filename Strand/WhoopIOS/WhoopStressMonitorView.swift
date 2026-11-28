#if os(iOS)
import SwiftUI
import StrandDesign
import StrandAnalytics
import WhoopStore

/// Stress Monitor detail: the real waking-hour stress timeline (same engine as the classic Stress screen).
/// With no signal it says so; it never falls back to a recovery/strain guess.
struct WhoopStressMonitorView: View {
    @EnvironmentObject private var repo: Repository
    @State private var hours: [DaytimeStress.HourPoint] = []
    @State private var dayMean: Double?
    @State private var maskedHours = 0
    @State private var highMinutes = 0
    @State private var loaded = false

    private var level: Double? {
        WhoopleStress.current(hourLevels: hours.map(\.level), dayMean: dayMean)
    }

    private var labelColor: Color {
        switch WhoopleStress.band(level) {
        case .low: return WhoopIOSDesign.strainBlue
        case .medium: return WhoopIOSDesign.recoveryGreen
        case .high: return WhoopIOSDesign.stressHigh
        case .noData: return WhoopIOSDesign.textSecondary
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                WhoopStressGauge(level: level ?? 0, diameter: 260)
                    .overlay(alignment: .center) {
                        VStack(spacing: 6) {
                            Text(WhoopleStress.valueText(level))
                                .font(WhoopType.hero(48))
                                .foregroundStyle(.white)
                            Text(WhoopleStress.label(level))
                                .font(WhoopType.labelCaps(14))
                                .tracking(1.2)
                                .foregroundStyle(labelColor)
                        }
                        .offset(y: 28)
                    }
                    .padding(.top, 12)

                WhoopCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("TODAY BY HOUR")
                            .font(WhoopType.rowCaps(12))
                            .tracking(0.8)
                            .foregroundStyle(WhoopIOSDesign.textSecondary)
                        if hours.compactMap(\.level).isEmpty {
                            Text(loaded ? "Not enough heart-rate data yet today. Wear your device and check back later."
                                        : "Reading today's heart rate…")
                                .font(WhoopType.body(14))
                                .foregroundStyle(WhoopIOSDesign.textBody)
                        } else {
                            hourBars
                            HStack {
                                stat("DAY AVG", WhoopleStress.valueText(dayMean))
                                stat("TIME HIGH", highMinutes >= 60 ? "\(highMinutes / 60)h \(highMinutes % 60)m" : "\(highMinutes)m")
                                stat("SCALE", "0–3")
                            }
                            if maskedHours > 0 {
                                Text("\(maskedHours) hour\(maskedHours == 1 ? "" : "s") left out while you were moving.")
                                    .font(WhoopType.caption(11))
                                    .foregroundStyle(WhoopIOSDesign.textTertiary)
                            }
                        }
                    }
                }
                .padding(.horizontal, WhoopIOSDesign.pageMargin)

                WhoopCoachCard(message: "Stress here is a heart-rate and HRV proxy, scored against your own calm hours. Pair it with Recovery before you push hard.")
                    .padding(.horizontal, WhoopIOSDesign.pageMargin)
            }
            .padding(.bottom, 40)
        }
        .whoopPageBackground()
        .navigationTitle("Stress Monitor")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .task(id: repo.refreshSeq) {
            if let snap = await StressDayCurve.today(repo: repo) {
                hours = snap.result.hours
                dayMean = snap.result.dayMean
                maskedHours = snap.result.activityMaskedHours
                highMinutes = snap.result.highStressMinutes
            } else {
                hours = []; dayMean = nil
            }
            loaded = true
        }
    }

    private var hourBars: some View {
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(hours, id: \.startTs) { h in
                let v = h.level
                VStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(v == nil ? WhoopIOSDesign.ringTrack : Self.color(v!))
                        .frame(height: max(4, CGFloat((v ?? 0) / 3) * 90))
                    Text(h.hour % 6 == 0 ? "\(h.hour)" : " ")
                        .font(WhoopType.caption(8))
                        .foregroundStyle(WhoopIOSDesign.textTertiary)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 110, alignment: .bottom)
    }

    private static func color(_ v: Double) -> Color {
        switch WhoopleStress.band(v) {
        case .low: return WhoopIOSDesign.strainBlue
        case .medium: return WhoopIOSDesign.recoveryGreen
        default: return WhoopIOSDesign.stressHigh
        }
    }

    private func stat(_ t: String, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(t)
                .font(WhoopType.caption(10))
                .foregroundStyle(WhoopIOSDesign.textSecondary)
            Text(v)
                .font(WhoopType.metric(20))
                .foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct WhoopStressGauge: View {
    var level: Double // 0...3
    var diameter: CGFloat = 200

    var body: some View {
        let frac = min(1, max(0, level / 3))
        ZStack {
            Circle()
                .trim(from: 0.08, to: 0.92)
                .stroke(
                    AngularGradient(
                        colors: [WhoopIOSDesign.strainBlue, WhoopIOSDesign.recoveryGreen, WhoopIOSDesign.stressHigh],
                        center: .center,
                        startAngle: .degrees(180),
                        endAngle: .degrees(360)
                    ),
                    style: StrokeStyle(lineWidth: max(8, diameter * 0.06), lineCap: .round)
                )
                .rotationEffect(.degrees(90))
                .opacity(0.35)
                .frame(width: diameter, height: diameter)
            Circle()
                .trim(from: 0.08, to: 0.08 + 0.84 * frac)
                .stroke(
                    AngularGradient(
                        colors: [WhoopIOSDesign.strainBlue, WhoopIOSDesign.recoveryGreen, WhoopIOSDesign.stressHigh],
                        center: .center,
                        startAngle: .degrees(180),
                        endAngle: .degrees(360)
                    ),
                    style: StrokeStyle(lineWidth: max(8, diameter * 0.06), lineCap: .round)
                )
                .rotationEffect(.degrees(90))
                .frame(width: diameter, height: diameter)
            HStack {
                Text("0.0").font(WhoopType.caption(10)).foregroundStyle(WhoopIOSDesign.textTertiary)
                Spacer()
                Text("3.0").font(WhoopType.caption(10)).foregroundStyle(WhoopIOSDesign.textTertiary)
            }
            .frame(width: diameter * 0.85)
            .offset(y: diameter * 0.38)
        }
        .frame(width: diameter, height: diameter * 0.72)
    }
}

#endif
