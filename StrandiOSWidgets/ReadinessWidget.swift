import WidgetKit
import SwiftUI

/// Whoople readiness: today's Recovery as a verdict you can read from the Lock Screen
/// (and a matching small Home Screen card). Same thresholds as the app's daily briefing:
/// 67+ primed, 34-66 steady, under 34 recover. No data shows "—", never a guess.
struct ReadinessWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    let entry: NOOPEntry

    private var recovery: Int? { entry.snapshot.recovery }

    private var verdict: String {
        guard let r = recovery else { return "Building baseline" }
        return r >= 67 ? "Primed to push" : (r >= 34 ? "Steady day" : "Recover today")
    }

    private var tint: Color {
        guard let r = recovery else { return .gray }
        if renderingMode != .fullColor { return .primary }
        let amber = Color(red: 232 / 255, green: 184 / 255, blue: 109 / 255)
        return r >= 67 ? amber
            : (r >= 34 ? Color(red: 0.925, green: 0.659, blue: 0)
               : Color(red: 0.831, green: 0, blue: 0.11))
    }

    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: Double(recovery ?? 0), in: 0...100) {
                Text("REC")
            } currentValueLabel: {
                Text(recovery.map(String.init) ?? "No data")
            }
            .gaugeStyle(.accessoryCircular)
            .tint(tint)
            .accessibilityLabel(Text("Recovery"))
            .accessibilityValue(Text(recovery.map { "\($0) percent" } ?? "unavailable"))
        case .accessoryInline:
            Text("Recovery \(recovery.map { "\($0)%" } ?? "No data") · \(verdict)")
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text("RECOVERY").font(.caption2).foregroundStyle(.secondary)
                Text(recovery.map { "\($0)%" } ?? "No data")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                Text(verdict).font(.caption)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Recovery"))
            .accessibilityValue(Text("\(recovery.map { "\($0) percent" } ?? "unavailable"), \(verdict)"))
        default:
            VStack(alignment: .leading, spacing: 6) {
                Text("READINESS")
                    .font(.system(size: 10, weight: .semibold)).tracking(1.0)
                    .foregroundStyle(Color(red: 0.54, green: 0.58, blue: 0.6))
                Spacer(minLength: 0)
                Text(recovery.map { "\($0)%" } ?? "No data")
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .foregroundStyle(tint)
                Text(verdict)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                ProgressView(value: Double(recovery ?? 0), total: 100).tint(tint)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct ReadinessWidget: Widget {
    let kind = "WhoopleReadinessWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: NOOPProvider()) { entry in
            ReadinessWidgetView(entry: entry)
                .containerBackground(Color(red: 0.067, green: 0.086, blue: 0.098), for: .widget)
        }
        .configurationDisplayName("Readiness")
        .description("Today's Recovery and what it means for training. Lock Screen and Home Screen.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}
