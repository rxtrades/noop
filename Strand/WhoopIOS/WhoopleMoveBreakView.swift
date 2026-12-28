#if os(iOS)
import SwiftUI
import StrandDesign
import StrandAnalytics

enum WhoopleSeatedMinutes {
    /// Ignore stale inactivity timestamps beyond this many minutes (stale prefs read as no sample).
    private static let maxInsightMinutes = 8 * 60

    /// Minutes continuously seated for the move-break ring (demo pins 52 min).
    static func current(now: Date = Date()) -> Int {
        if WhoopleRestyleDemo.isActive { return 52 }
        return rawMinutes(now: now) ?? 0
    }

    /// Home move insight; nil when the timestamp is missing or too old to trust.
    static func insightMinutes(now: Date = Date()) -> Int? {
        if WhoopleRestyleDemo.isActive { return 52 }
        guard let raw = rawMinutes(now: now), raw > 0, raw <= maxInsightMinutes else { return nil }
        return raw
    }

    private static func rawMinutes(now: Date) -> Int? {
        let d = UserDefaults.standard
        let ts: Int? = {
            let lastBuzz = d.integer(forKey: "inactivity.lastBuzzAt")
            if lastBuzz > 0 { return lastBuzz }
            let boutEnd = d.integer(forKey: "inactivity.lastBuzzedBoutEnd")
            if boutEnd > 0 { return boutEnd }
            return nil
        }()
        guard let ts else { return nil }
        let elapsed = Int(now.timeIntervalSince1970) - ts
        guard elapsed >= 0 else { return nil }
        return elapsed / 60
    }
}

/// Move-break screen (mockup 05): seated ring hero, actions inside glass, cream-sheet timeline.
struct WhoopleMoveBreakView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @StateObject private var inactivity = InactivityPrefs()

    var onStartWalk: (() -> Void)?
    var onSnooze: (() -> Void)?

    private var seatedMinutes: Int { WhoopleSeatedMinutes.current() }
    private var threshold: Int { max(inactivity.thresholdMinutes, 1) }
    private var ringFraction: Double { min(1, Double(seatedMinutes) / Double(threshold)) }

    var body: some View {
        VStack(spacing: 0) {
            heroColumn
            WhoopleCreamSheet {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        moveBreakTimeline
                        HStack(spacing: 12) {
                            remindAfterCard
                            activeHoursCard
                        }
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
        .toolbar(.hidden, for: .navigationBar)
    }

    private var heroColumn: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 16)

            WhoopleGlassCard {
                HStack(alignment: .center, spacing: 16) {
                    WhoopleRestyleMetricRing(
                        fraction: ringFraction,
                        displayValue: Double(seatedMinutes),
                        format: { String(format: "%.0f", $0) },
                        accent: WhoopleRestylePalette.heroAmberSoft,
                        valueSuffix: "min",
                        diameter: 76,
                        lineWidth: 3,
                        onHeroGlass: true
                    )
                    VStack(alignment: .leading, spacing: 6) {
                        Text("SEATED NOW")
                            .font(WhoopType.labelCaps(10))
                            .tracking(WhoopType.labelTracking)
                            .textCase(.uppercase)
                            .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                        Text("Time for a move break")
                            .font(WhoopType.cardTitle(20))
                            .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                            .fixedSize(horizontal: false, vertical: true)
                        Text("Reminder after \(threshold) min.")
                            .font(WhoopType.caption(12))
                            .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                    }
                    Spacer(minLength: 0)
                }

                HStack(spacing: 10) {
                    Button { onStartWalk?() } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "figure.walk")
                                .font(.system(size: 14, weight: .semibold))
                            Text("Start 3 min walk")
                                .font(WhoopType.cardTitle(15))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Capsule(style: .continuous).fill(Color.white))
                        .foregroundStyle(WhoopleRestylePalette.ink)
                    }
                    .buttonStyle(.plain)

                    Button { onSnooze?() } label: {
                        Text("Snooze 10 min")
                            .font(WhoopType.cardTitle(15))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                Capsule(style: .continuous)
                                    .stroke(WhoopleRestylePalette.glassBorder(colorScheme), lineWidth: 1)
                            )
                            .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 14)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 8)
        }
        .background {
            WhoopleHeroBackground()
                .ignoresSafeArea(edges: .top)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(WhoopleRestylePalette.ink)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Color.black.opacity(0.2)))
                }
                .buttonStyle(.plain)
                Spacer()
            }
            Text("Move")
                .font(WhoopType.title(32))
                .foregroundStyle(WhoopleRestylePalette.ink)
            Text("Stand up before the seated clock runs out.")
                .font(WhoopType.body(14))
                .foregroundStyle(.white.opacity(0.82))
        }
    }

    private var moveBreakTimeline: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Today's move breaks")
                    .font(WhoopType.labelCaps())
                    .textCase(.uppercase)
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                Spacer()
                Text("4 of 5 taken")
                    .font(WhoopType.cardTitle(16))
                    .foregroundStyle(WhoopleRestylePalette.accentCyan)
            }
            VStack(spacing: 0) {
                timelineRow(time: "9:15 AM", title: "3 min walk", style: .done)
                divider
                timelineRow(time: "11:40 AM", title: "3 min walk", style: .done)
                divider
                timelineRow(time: "1:20 PM", title: "3 min walk", style: .done)
                divider
                timelineRow(time: "3:05 PM", title: "3 min walk", style: .done)
                divider
                timelineRow(time: "2:10 PM", title: "Skipped", style: .skipped)
                divider
                timelineRow(time: "Now", title: "Due now", style: .due)
            }
        }
    }

    private var divider: some View {
        Rectangle().fill(WhoopleRestylePalette.secondaryText(colorScheme).opacity(0.15)).frame(height: 1)
    }

    private enum RowStyle { case done, skipped, due, upcoming }

    private func timelineRow(time: String, title: String, style: RowStyle) -> some View {
        HStack(alignment: .top, spacing: 12) {
            timelineIcon(style)
            VStack(alignment: .leading, spacing: 2) {
                Text(time)
                    .font(WhoopType.caption(11))
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                Text(title)
                    .font(WhoopType.body(15))
                    .foregroundStyle(rowTitleColor(style))
            }
            Spacer()
        }
        .padding(.vertical, 10)
    }

    private func rowTitleColor(_ style: RowStyle) -> Color {
        switch style {
        case .due: return WhoopleRestylePalette.heroAmber
        case .skipped: return WhoopleRestylePalette.secondaryText(colorScheme)
        default: return WhoopleRestylePalette.primaryText(colorScheme)
        }
    }

    @ViewBuilder private func timelineIcon(_ style: RowStyle) -> some View {
        switch style {
        case .done:
            ZStack {
                Circle().fill(WhoopleRestylePalette.ink.opacity(0.85)).frame(width: 22, height: 22)
                Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(WhoopleRestylePalette.ink)
            }
        case .skipped:
            Circle().stroke(WhoopleRestylePalette.secondaryText(colorScheme).opacity(0.4), lineWidth: 1.5)
                .frame(width: 22, height: 22)
        case .due:
            Circle().stroke(WhoopleRestylePalette.heroAmber, lineWidth: 2).frame(width: 22, height: 22)
        case .upcoming:
            Circle().stroke(WhoopleRestylePalette.secondaryText(colorScheme).opacity(0.35), lineWidth: 1.5)
                .frame(width: 22, height: 22)
        }
    }

    private var remindAfterCard: some View {
        WhoopleCreamCard {
            VStack(alignment: .leading, spacing: 4) {
                Text("Remind after")
                    .font(WhoopType.labelCaps(10))
                    .textCase(.uppercase)
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                Text("\(threshold) min seated")
                    .font(WhoopType.cardTitle(16))
                    .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
            }
        }
    }

    private var activeHoursCard: some View {
        WhoopleCreamCard {
            VStack(alignment: .leading, spacing: 4) {
                Text("Active hours")
                    .font(WhoopType.labelCaps(10))
                    .textCase(.uppercase)
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                Text("9 AM to 9 PM")
                    .font(WhoopType.cardTitle(16))
                    .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
            }
        }
    }
}

#endif