#if os(iOS)
import SwiftUI
import StrandDesign
import StrandAnalytics

enum WhoopleSeatedMinutes {
    /// Minutes continuously seated for the move-break ring (demo pins 52 min).
    static func current(now: Date = Date()) -> Int {
        if WhoopleRestyleDemo.isActive { return 52 }
        let d = UserDefaults.standard
        let lastBuzz = d.integer(forKey: "inactivity.lastBuzzAt")
        if lastBuzz > 0 {
            let elapsed = Int(now.timeIntervalSince1970) - lastBuzz
            return max(0, elapsed / 60)
        }
        let boutEnd = d.integer(forKey: "inactivity.lastBuzzedBoutEnd")
        if boutEnd > 0 {
            let elapsed = Int(now.timeIntervalSince1970) - boutEnd
            return max(0, elapsed / 60)
        }
        return 0
    }
}

/// Move-break screen (mockup 05): seated ring hero, actions, cream-sheet timeline + settings.
struct WhoopleMoveBreakView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @StateObject private var inactivity = InactivityPrefs()

    var onStartWalk: (() -> Void)?
    var onSnooze: (() -> Void)?

    private var seatedMinutes: Int { WhoopleSeatedMinutes.current() }
    private var threshold: Int { max(inactivity.thresholdMinutes, 1) }
    private var ringFraction: Double { min(1, Double(seatedMinutes) / Double(threshold)) }

    private var activeHoursLabel: String {
        let start = Self.clockLabel(minutes: inactivity.activeStartMinutes)
        let end = Self.clockLabel(minutes: inactivity.activeEndMinutes)
        return "\(start) to \(end)"
    }

    var body: some View {
        ZStack(alignment: .top) {
            WhoopleHeroBackground()
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 0) {
                    header
                        .padding(.horizontal, 20)
                        .padding(.top, 8)
                        .padding(.bottom, 20)

                    WhoopleGlassCard {
                        VStack(spacing: 18) {
                            Text("Seated")
                                .font(WhoopType.labelCaps())
                                .textCase(.uppercase)
                                .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                            WhoopMetricRing(
                                fraction: ringFraction,
                                displayValue: Double(seatedMinutes),
                                format: { String(format: "%.0f", $0) },
                                accent: WhoopleRestylePalette.accentCyan,
                                size: .detail,
                                valueSuffix: "m"
                            )
                            Text("You've been still for \(seatedMinutes) min")
                                .font(WhoopType.body(15))
                                .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .padding(.horizontal, 20)

                    HStack(spacing: 12) {
                        Button {
                            onStartWalk?()
                        } label: {
                            Text("Start 3 min walk")
                                .font(WhoopType.cardTitle(16))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .fill(WhoopleRestylePalette.accentCyan)
                                )
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)

                        Button {
                            onSnooze?()
                        } label: {
                            Text("Snooze")
                                .font(WhoopType.cardTitle(16))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .stroke(WhoopleRestylePalette.glassBorder, lineWidth: 1)
                                )
                                .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 16)

                    WhoopleCreamSheet {
                        VStack(alignment: .leading, spacing: 20) {
                            moveBreakTimeline
                            settingsCard
                            activeHoursCard
                        }
                    }
                    .padding(.top, 28)
                }
            }
        }
        .navigationBarHidden(true)
    }

    private var header: some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(.plain)
            Spacer()
            Text("Move break")
                .font(WhoopType.cardTitle(17))
                .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
            Spacer()
            Color.clear.frame(width: 40, height: 40)
        }
    }

    private var moveBreakTimeline: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Today's move breaks")
                .font(WhoopType.labelCaps())
                .textCase(.uppercase)
                .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
            Text("4 of 5 taken")
                .font(WhoopType.cardTitle(20))
                .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
            WhoopleMoveBreakStreakRow(
                completed: WhoopleRestyleDemo.isActive
                    ? [true, true, true, true, true, false, false]
                    : Array(repeating: false, count: 7)
            )
            VStack(spacing: 0) {
                timelineRow(time: "9:42 AM", title: "3 min walk", done: true)
                Divider().opacity(0.25)
                timelineRow(time: "11:15 AM", title: "3 min walk", done: true)
                Divider().opacity(0.25)
                timelineRow(time: "1:05 PM", title: "3 min walk", done: true)
                Divider().opacity(0.25)
                timelineRow(time: "3:30 PM", title: "3 min walk", done: true)
                Divider().opacity(0.25)
                timelineRow(time: "Next", title: "Due soon", done: false)
            }
            .padding(.top, 4)
        }
    }

    private func timelineRow(time: String, title: String, done: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(done ? WhoopleRestylePalette.accentCyan : WhoopleRestylePalette.secondaryText(colorScheme))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(WhoopType.body(15))
                    .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                Text(time)
                    .font(WhoopType.caption(11))
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
            }
            Spacer()
        }
        .padding(.vertical, 10)
    }

    private var settingsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Remind after")
                .font(WhoopType.labelCaps())
                .textCase(.uppercase)
                .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
            Picker("Remind after", selection: $inactivity.thresholdMinutes) {
                ForEach(SedentaryDetector.sensitivityPresetsMinutes, id: \.self) { m in
                    Text("\(m) min").tag(m)
                }
            }
            .pickerStyle(.segmented)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.04))
        )
    }

    private var activeHoursCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: $inactivity.activeHoursEnabled) {
                Text("Active hours")
                    .font(WhoopType.cardTitle(16))
                    .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
            }
            .tint(WhoopleRestylePalette.accentCyan)
            if inactivity.activeHoursEnabled {
                HStack {
                    DatePicker(
                        "Start",
                        selection: activeStartBinding,
                        displayedComponents: .hourAndMinute
                    )
                    .labelsHidden()
                    Text("to")
                        .font(WhoopType.body(14))
                        .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                    DatePicker(
                        "End",
                        selection: activeEndBinding,
                        displayedComponents: .hourAndMinute
                    )
                    .labelsHidden()
                }
                Text(activeHoursLabel)
                    .font(WhoopType.caption(12))
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.04))
        )
    }

    private var activeStartBinding: Binding<Date> {
        Binding(
            get: { Self.date(fromMinutes: inactivity.activeStartMinutes) },
            set: { inactivity.activeStartMinutes = Self.minutes(from: $0) }
        )
    }

    private var activeEndBinding: Binding<Date> {
        Binding(
            get: { Self.date(fromMinutes: inactivity.activeEndMinutes) },
            set: { inactivity.activeEndMinutes = Self.minutes(from: $0) }
        )
    }

    private static func date(fromMinutes minutes: Int) -> Date {
        let cal = Calendar.current
        let h = minutes / 60
        let m = minutes % 60
        return cal.date(bySettingHour: h, minute: m, second: 0, of: Date()) ?? Date()
    }

    private static func minutes(from date: Date) -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    private static func clockLabel(minutes: Int) -> String {
        let h24 = minutes / 60
        let m = minutes % 60
        let h12 = ((h24 + 11) % 12) + 1
        let suffix = h24 < 12 ? "AM" : "PM"
        if m == 0 { return "\(h12) \(suffix)" }
        return "\(h12):\(String(format: "%02d", m)) \(suffix)"
    }
}

#endif