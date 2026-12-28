import WidgetKit
import SwiftUI

/// Board 3 Screen 12: Apex Home Screen widgets. Light, dark, and Clear/tinted modes
/// all go through `containerBackground` plus `widgetAccentable` on the hero digits.

private enum ApexWidgetPaint {
    static let stone = Color(red: 239 / 255, green: 236 / 255, blue: 230 / 255)
    static let ink = Color(red: 17 / 255, green: 17 / 255, blue: 17 / 255)
    static let muted = Color(red: 138 / 255, green: 136 / 255, blue: 130 / 255)
    static let cardDark = Color(red: 17 / 255, green: 17 / 255, blue: 20 / 255)
    static let neonCyan = Color(red: 56 / 255, green: 189 / 255, blue: 248 / 255)
    static let neonViolet = Color(red: 168 / 255, green: 85 / 255, blue: 247 / 255)
    static let neonPink = Color(red: 236 / 255, green: 72 / 255, blue: 153 / 255)
    static let neonAmber = Color(red: 251 / 255, green: 146 / 255, blue: 60 / 255)
    static let neonGreen = Color(red: 74 / 255, green: 222 / 255, blue: 128 / 255)
}

private struct ApexWidgetCanvas: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        if renderingMode == .accented {
            Color.clear
        } else {
            scheme == .dark ? Color.black : ApexWidgetPaint.stone
        }
    }
}

private struct ApexDotMatrix: View {
    var text: String
    var color: Color
    var dot: CGFloat = 3.4
    var gap: CGFloat = 1.8
    var charGap: CGFloat = 6

    var body: some View {
        let layout = WhoopleDotMatrix.layout(
            text,
            dot: Double(dot),
            gap: Double(gap),
            charGap: Double(charGap)
        )
        Canvas { context, _ in
            for item in layout.dots {
                let rect = CGRect(
                    x: item.x - item.radius,
                    y: item.y - item.radius,
                    width: item.radius * 2,
                    height: item.radius * 2
                )
                context.fill(Path(ellipseIn: rect), with: .color(color))
            }
        }
        .frame(width: layout.width, height: layout.height)
        .widgetAccentable()
        .accessibilityLabel(text)
    }
}

private func durationGlyph(_ minutes: Int?) -> String {
    WhoopleDotMatrix.durationGlyph(minutes.map(Double.init))
}

private func sleepLabel(_ minutes: Int?) -> String {
    guard let minutes, minutes > 0 else { return "--" }
    return "\(minutes / 60)h \(String(format: "%02d", minutes % 60))m"
}

struct WhoopleApexWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct WhoopleApexWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> WhoopleApexWidgetEntry {
        WhoopleApexWidgetEntry(date: Date(), snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (WhoopleApexWidgetEntry) -> Void) {
        let fallback: WidgetSnapshot = context.isPreview ? .placeholder : .unavailable
        completion(WhoopleApexWidgetEntry(date: Date(), snapshot: WidgetSnapshot.load() ?? fallback))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WhoopleApexWidgetEntry>) -> Void) {
        let snap = WidgetSnapshot.load() ?? .unavailable
        let next = Calendar.current.date(byAdding: .minute, value: 15, to: Date()) ?? Date().addingTimeInterval(900)
        completion(Timeline(entries: [WhoopleApexWidgetEntry(date: Date(), snapshot: snap)], policy: .after(next)))
    }
}

struct WhoopleApexSmartCareView: View {
    @Environment(\.colorScheme) private var scheme
    let entry: WhoopleApexWidgetEntry

    var body: some View {
        let snap = entry.snapshot
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Whoople")
                    .font(.system(size: 13, weight: .bold))
                Spacer()
                Text("Smart Care")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(scheme == .dark ? ApexWidgetPaint.muted : ApexWidgetPaint.ink.opacity(0.55))
            }
            .foregroundStyle(scheme == .dark ? .white : ApexWidgetPaint.ink)
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    ApexDotMatrix(
                        text: snap.recovery.map { "\($0)%" } ?? "--",
                        color: scheme == .dark ? .white : ApexWidgetPaint.ink,
                        dot: 4.2, gap: 2.2, charGap: 8
                    )
                    Text("Recovery")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(scheme == .dark ? ApexWidgetPaint.neonViolet : ApexWidgetPaint.muted)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 6) {
                    metric("Sleep", sleepLabel(snap.sleepMin), ApexWidgetPaint.neonCyan)
                    metric("Sugar", snap.sugarG.map { "\(Int($0.rounded()))g" } ?? "--", ApexWidgetPaint.neonAmber)
                    metric("Glucose", snap.glucoseMgdl.map { "\($0)" } ?? "--", ApexWidgetPaint.neonPink)
                    metric("Steps", snap.steps.map { $0.formatted() } ?? "--", ApexWidgetPaint.neonGreen)
                }
            }
        }
        .padding(14)
    }

    private func metric(_ label: String, _ value: String, _ tint: Color) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(scheme == .dark ? ApexWidgetPaint.muted : ApexWidgetPaint.ink.opacity(0.55))
            Text(value)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(scheme == .dark ? tint : ApexWidgetPaint.ink)
                .widgetAccentable()
        }
    }
}

struct WhoopleApexMetricWidgetView: View {
    @Environment(\.colorScheme) private var scheme
    let title: String
    let glyph: String
    let caption: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(scheme == .dark ? ApexWidgetPaint.muted : ApexWidgetPaint.ink.opacity(0.55))
            Spacer(minLength: 0)
            ApexDotMatrix(
                text: glyph,
                color: scheme == .dark ? .white : ApexWidgetPaint.ink,
                dot: 4.0, gap: 2.1, charGap: 7
            )
            Text(caption)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(scheme == .dark ? tint : ApexWidgetPaint.muted)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

struct WhoopleApexStepsCarbsView: View {
    @Environment(\.colorScheme) private var scheme
    let entry: WhoopleApexWidgetEntry

    var body: some View {
        let steps = entry.snapshot.stepsWeek ?? Array(repeating: 0, count: 7)
        let carbs = entry.snapshot.carbsWeek ?? Array(repeating: 0, count: 7)
        let maxSteps = max(steps.max() ?? 1, 1)
        let maxCarbs = max(carbs.max() ?? 1, 1)
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Steps & Carbs")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(scheme == .dark ? .white : ApexWidgetPaint.ink)
                Spacer()
                Text("7 days")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(scheme == .dark ? ApexWidgetPaint.muted : ApexWidgetPaint.ink.opacity(0.55))
            }
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(0..<7, id: \.self) { i in
                    VStack(spacing: 4) {
                        HStack(alignment: .bottom, spacing: 3) {
                            Capsule()
                                .fill(scheme == .dark ? ApexWidgetPaint.neonGreen : ApexWidgetPaint.ink)
                                .frame(width: 7, height: max(6, 54 * CGFloat(steps[safe: i] ?? 0) / CGFloat(maxSteps)))
                                .widgetAccentable()
                            Capsule()
                                .fill(scheme == .dark ? ApexWidgetPaint.neonAmber : ApexWidgetPaint.muted)
                                .frame(width: 7, height: max(6, 54 * CGFloat(carbs[safe: i] ?? 0) / CGFloat(maxCarbs)))
                                .widgetAccentable()
                        }
                        Text(["M", "T", "W", "T", "F", "S", "S"][i])
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(scheme == .dark ? ApexWidgetPaint.muted : ApexWidgetPaint.ink.opacity(0.5))
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            HStack {
                Text(entry.snapshot.steps.map { "\($0.formatted()) steps" } ?? "--")
                Spacer()
                Text(entry.snapshot.carbsG.map { "\(Int($0.rounded()))g carbs" } ?? "--")
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(scheme == .dark ? .white : ApexWidgetPaint.ink)
        }
        .padding(14)
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

private func apexWidgetBackground<V: View>(_ view: V) -> some View {
    Group {
        if #available(iOS 17.0, *) {
            view.containerBackground(for: .widget) { ApexWidgetCanvas() }
        } else {
            view.background(ApexWidgetCanvas())
        }
    }
}

struct WhoopleApexSmartCareWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WhoopleApexSmartCare", provider: WhoopleApexWidgetProvider()) { entry in
            apexWidgetBackground(WhoopleApexSmartCareView(entry: entry))
        }
        .configurationDisplayName("Whoople Smart Care")
        .description("Recovery, sleep, sugar, glucose, and steps at a glance.")
        .supportedFamilies([.systemMedium])
    }
}

struct WhoopleApexSleepWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WhoopleApexSleep", provider: WhoopleApexWidgetProvider()) { entry in
            apexWidgetBackground(
                WhoopleApexMetricWidgetView(
                    title: "Last night",
                    glyph: durationGlyph(entry.snapshot.sleepMin),
                    caption: "Sleep",
                    tint: ApexWidgetPaint.neonViolet
                )
            )
        }
        .configurationDisplayName("Last Night Sleep")
        .description("Dot-matrix sleep duration from last night.")
        .supportedFamilies([.systemSmall])
    }
}

struct WhoopleApexSugarWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WhoopleApexSugar", provider: WhoopleApexWidgetProvider()) { entry in
            apexWidgetBackground(
                WhoopleApexMetricWidgetView(
                    title: "Sugar",
                    glyph: entry.snapshot.sugarG.map { "\(Int($0.rounded()))g" } ?? "--",
                    caption: "Limit 25g",
                    tint: ApexWidgetPaint.neonAmber
                )
            )
        }
        .configurationDisplayName("Sugar Limit")
        .description("Today's sugar against the 25g limit.")
        .supportedFamilies([.systemSmall])
    }
}

struct WhoopleApexTriggersWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WhoopleApexTriggers", provider: WhoopleApexWidgetProvider()) { entry in
            apexWidgetBackground(
                WhoopleApexMetricWidgetView(
                    title: "Triggers",
                    glyph: "\(entry.snapshot.triggersStacked ?? 0)/3",
                    caption: "This morning",
                    tint: ApexWidgetPaint.neonPink
                )
            )
        }
        .configurationDisplayName("Triggers")
        .description("How many morning triggers stacked today.")
        .supportedFamilies([.systemSmall])
    }
}

struct WhoopleApexGlucoseWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WhoopleApexGlucose", provider: WhoopleApexWidgetProvider()) { entry in
            apexWidgetBackground(
                WhoopleApexMetricWidgetView(
                    title: "Glucose",
                    glyph: entry.snapshot.glucoseMgdl.map { "\($0)" } ?? "--",
                    caption: "Dexcom G7",
                    tint: ApexWidgetPaint.neonCyan
                )
            )
        }
        .configurationDisplayName("Glucose")
        .description("Latest Dexcom or Apple Health glucose.")
        .supportedFamilies([.systemSmall])
    }
}

struct WhoopleApexStepsCarbsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WhoopleApexStepsCarbs", provider: WhoopleApexWidgetProvider()) { entry in
            apexWidgetBackground(WhoopleApexStepsCarbsView(entry: entry))
        }
        .configurationDisplayName("Steps & Carbs")
        .description("Seven-day steps and carbs bars.")
        .supportedFamilies([.systemMedium])
    }
}
