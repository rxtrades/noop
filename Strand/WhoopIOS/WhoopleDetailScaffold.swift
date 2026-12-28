#if os(iOS)
import SwiftUI
import StrandDesign

// MARK: - Detail shell

struct WhoopleDetailScaffold<Hero: View, Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    var contextLine: String
    var hero: () -> Hero
    var editorialLine: String?
    var deltaPill: String?
    private var content: () -> Content

    init(
        contextLine: String,
        editorialLine: String? = nil,
        deltaPill: String? = nil,
        @ViewBuilder hero: @escaping () -> Hero,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.contextLine = contextLine
        self.editorialLine = editorialLine
        self.deltaPill = deltaPill
        self.hero = hero
        self.content = content
    }

    var body: some View {
        ZStack(alignment: .top) {
            WhoopleHeroBackground().ignoresSafeArea(edges: .top)
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                            .frame(width: 40, height: 40)
                            .background(Circle().fill(colorScheme == .dark ? Color(hex: "#1C1C21") : Color.white))
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    Text(contextLine)
                        .font(WhoopType.labelCaps(12))
                        .tracking(WhoopType.labelTracking)
                        .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                    Spacer()
                    Color.clear.frame(width: 40, height: 40)
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
            }

            VStack(spacing: 0) {
                Spacer().frame(height: 56)
                WhoopleCreamSheet(topPadding: 16) {
                    ScrollView {
                        VStack(spacing: 22) {
                            hero()
                            if let deltaPill {
                                WhoopleDetailDeltaPill(text: deltaPill)
                            }
                            if let editorialLine {
                                Text(editorialLine)
                                    .font(.system(.title3, design: .serif))
                                    .multilineTextAlignment(.center)
                                    .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                                    .frame(maxWidth: .infinity)
                                    .padding(.horizontal, 8)
                            }
                            content()
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.bottom, 8)
                    }
                    .scrollIndicators(.hidden)
                    .whoopleScrollFloatingTabBarClearance()
                }
                .ignoresSafeArea(edges: .bottom)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
    }
}

struct WhoopleDetailDeltaPill: View {
    @Environment(\.colorScheme) private var colorScheme
    var text: String

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(WhoopleRestylePalette.ringStrain)
                .frame(width: 6, height: 6)
            Text(text)
                .font(WhoopType.caption(12))
                .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(WhoopleRestylePalette.ringSleep.opacity(colorScheme == .dark ? 0.22 : 0.45))
        )
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Tick gauge

struct WhoopleTickGauge: View {
    @Environment(\.colorScheme) private var colorScheme
    var fraction: Double
    var valueText: String
    var label: LocalizedStringKey
    var accent: Color

    private let tickCount = 48
    private var clamped: Double { min(max(fraction, 0), 1) }

    var body: some View {
        ZStack {
            ForEach(0..<tickCount, id: \.self) { index in
                let threshold = Double(index + 1) / Double(tickCount)
                let filled = threshold <= clamped + 0.001
                Capsule(style: .continuous)
                    .fill(
                        filled
                            ? accent
                            : WhoopleRestylePalette.secondaryText(colorScheme).opacity(0.28)
                    )
                    .frame(width: 4, height: filled ? 20 : 14)
                    .offset(y: -96)
                    .rotationEffect(.degrees(Double(index) / Double(tickCount) * 360))
            }
            VStack(spacing: 6) {
                WhoopleWordmark(size: 11)
                    .opacity(0.55)
                Text(valueText)
                    .font(.system(size: 64, weight: .ultraLight, design: .rounded))
                    .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                    .monospacedDigit()
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                Text(label)
                    .font(WhoopType.labelCaps(11))
                    .tracking(WhoopType.labelTracking)
                    .textCase(.uppercase)
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
            }
        }
        .frame(height: 230)
        .frame(maxWidth: .infinity)
    }
}

struct WhoopleStatTile: View {
    @Environment(\.colorScheme) private var colorScheme
    var title: String
    var value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(WhoopType.labelCaps(10))
                .tracking(0.6)
                .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
            Text(value)
                .font(.system(size: 28, weight: .light, design: .rounded))
                .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                .monospacedDigit()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white.opacity(colorScheme == .dark ? 0.07 : 0.55))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(WhoopleRestyleLayout.sheetCardBorder, lineWidth: 1)
                )
        )
    }
}

// MARK: - Cream metric rows

struct WhoopleDetailMetricsCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        WhoopleCreamCard {
            VStack(spacing: 0) { content() }
        }
    }
}

struct WhoopleDetailSleepBarRow: View {
    @Environment(\.colorScheme) private var colorScheme
    var icon: String
    var label: String
    var percent: Double?
    var band: Int

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                .frame(width: 26)
            Text(label)
                .font(WhoopType.rowCaps(12))
                .tracking(0.8)
                .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 8)
            WhoopleDetailSleepBandLegend(activeBand: band)
            Text(percent.map { "\(Int($0.rounded()))%" } ?? WhoopleRestyleCopy.noData)
                .font(WhoopType.metric(17))
                .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                .monospacedDigit()
                .frame(width: 48, alignment: .trailing)
        }
        .padding(.vertical, 12)
    }
}

struct WhoopleDetailSleepBandLegend: View {
    @Environment(\.colorScheme) private var colorScheme
    var activeBand: Int

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { i in
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(bandColor(i))
                    .frame(width: 20, height: 5)
            }
        }
    }

    private func bandColor(_ i: Int) -> Color {
        if i == activeBand {
            switch i {
            case 0: return Color(hex: "#D4835C")
            case 1: return WhoopleRestylePalette.secondaryText(colorScheme).opacity(0.45)
            default: return WhoopleRestylePalette.ringStrain
            }
        }
        return WhoopleRestylePalette.secondaryText(colorScheme).opacity(0.2)
    }
}

struct WhoopleDetailMetricTrendRow: View {
    @Environment(\.colorScheme) private var colorScheme
    var icon: String
    var label: LocalizedStringKey
    var value: String
    var current: Double?
    var baseline: Double?
    var higherIsBetter: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                .frame(width: 28)
            Text(label)
                .font(WhoopType.rowCaps(12))
                .tracking(0.8)
                .textCase(.uppercase)
                .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                .lineLimit(2)
                .minimumScaleFactor(0.85)
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                Text(value)
                    .font(WhoopType.metric(20))
                    .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                    .monospacedDigit()
                if let baseline, let current {
                    WhoopleDetailTrendBadge(
                        current: current,
                        baseline: baseline,
                        higherIsBetter: higherIsBetter
                    )
                }
            }
        }
        .frame(minHeight: 52)
        .padding(.vertical, 4)
    }
}

struct WhoopleDetailTrendBadge: View {
    @Environment(\.colorScheme) private var colorScheme
    var current: Double
    var baseline: Double
    var higherIsBetter: Bool

    private var delta: Double { current - baseline }
    private var improved: Bool {
        if higherIsBetter { return delta >= 0 } else { return delta <= 0 }
    }
    private var isFlat: Bool {
        guard baseline != 0 else { return abs(delta) < 0.5 }
        return abs(delta / baseline) < 0.03
    }

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: isFlat ? "circle.fill" : (delta >= 0 ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill"))
                .font(.system(size: isFlat ? 5 : 8, weight: .bold))
            Text(formatBaseline)
                .font(WhoopType.caption(11))
                .monospacedDigit()
        }
        .foregroundStyle(
            isFlat
                ? WhoopleRestylePalette.secondaryText(colorScheme)
                : (improved ? WhoopleRestylePalette.ringStrain : Color(hex: "#D4835C"))
        )
    }

    private var formatBaseline: String {
        if baseline == floor(baseline) { return "\(Int(baseline.rounded()))" }
        return String(format: "%.1f", baseline)
    }
}

struct WhoopleDetailVsBaselineLegend: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "arrowtriangle.up.fill")
                .font(.system(size: 8))
                .foregroundStyle(WhoopleRestylePalette.ringStrain)
            Image(systemName: "arrowtriangle.down.fill")
                .font(.system(size: 8))
                .foregroundStyle(Color(hex: "#D4835C"))
            Text("Last 30 days vs. baseline")
                .font(WhoopType.caption(11))
                .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(Color.white.opacity(colorScheme == .dark ? 0.08 : 0.45))
        )
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }
}

struct WhoopleDetailHypnogram: View {
    @Environment(\.colorScheme) private var colorScheme
    var deepMin: Double
    var remMin: Double
    var lightMin: Double
    var awakeMin: Double

    private var total: Double { max(deepMin + remMin + lightMin + awakeMin, 1) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { geo in
                let w = geo.size.width
                HStack(spacing: 0) {
                    stage(width: w * awakeMin / total, color: Color(hex: "#E8B86D").opacity(0.85))
                    stage(width: w * lightMin / total, color: WhoopleRestylePalette.ringSleep.opacity(0.55))
                    stage(width: w * deepMin / total, color: WhoopleRestylePalette.ringStrain.opacity(0.85))
                    stage(width: w * remMin / total, color: WhoopleRestylePalette.ringSleep)
                }
                .frame(height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .frame(height: 56)
            HStack(spacing: 12) {
                legend(Color(hex: "#E8B86D").opacity(0.85), "Awake")
                legend(WhoopleRestylePalette.ringSleep.opacity(0.55), "Light")
                legend(WhoopleRestylePalette.ringStrain.opacity(0.85), "SWS")
                legend(WhoopleRestylePalette.ringSleep, "REM")
            }
        }
    }

    private func stage(width: CGFloat, color: Color) -> some View {
        Rectangle().fill(color).frame(width: max(width, 0))
    }

    private func legend(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(title)
                .font(WhoopType.caption(10))
                .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
        }
    }
}

struct WhoopleDetailEfficiencyBar: View {
    @Environment(\.colorScheme) private var colorScheme
    var efficiency: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("SLEEP EFFICIENCY")
                    .font(WhoopType.rowCaps(12))
                    .tracking(0.8)
                    .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                Spacer()
                Text("\(Int(efficiency.rounded()))%")
                    .font(WhoopType.metric(17))
                    .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                    .monospacedDigit()
            }
            GeometryReader { geo in
                let asleep = min(max(efficiency / 100, 0), 1)
                ZStack(alignment: .leading) {
                    Capsule().fill(WhoopleRestylePalette.secondaryText(colorScheme).opacity(0.2))
                    Capsule().fill(WhoopleRestylePalette.ringStrain)
                        .frame(width: geo.size.width * asleep)
                }
            }
            .frame(height: 10)
            HStack {
                Text("Asleep")
                    .font(WhoopType.caption())
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                Spacer()
                Text("In bed")
                    .font(WhoopType.caption())
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
            }
        }
    }
}

struct WhoopleDetailContributorsCard: View {
    @Environment(\.colorScheme) private var colorScheme
    let title: String
    let items: [WhoopContributor]

    private static func color(_ l: WhoopleContributors.Level) -> Color {
        switch l {
        case .optimal: return WhoopleRestylePalette.ringStrain
        case .good: return WhoopleRestylePalette.ringSleep
        case .fair: return Color(hex: "#E8B86D")
        case .attention: return Color(hex: "#D4835C")
        }
    }

    var body: some View {
        WhoopleCreamCard {
            VStack(alignment: .leading, spacing: 14) {
                Text(title.uppercased())
                    .font(WhoopType.labelCaps())
                    .tracking(WhoopType.labelTracking)
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                ForEach(items) { item in row(item) }
            }
        }
    }

    private func row(_ item: WhoopContributor) -> some View {
        let level = item.score.map(WhoopleContributors.level(forScore:))
        let tint = level.map(Self.color) ?? WhoopleRestylePalette.secondaryText(colorScheme).opacity(0.35)
        let valueText = item.valueText == "—" ? WhoopleRestyleCopy.noData : item.valueText
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(item.name)
                    .font(WhoopType.body(14))
                    .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                Spacer()
                Text(valueText)
                    .font(WhoopType.metric(17))
                    .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                    .monospacedDigit()
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(WhoopleRestylePalette.secondaryText(colorScheme).opacity(0.18))
                    if let s = item.score {
                        Capsule().fill(tint).frame(width: max(6, g.size.width * s))
                    }
                }
            }
            .frame(height: 6)
            if let detail = item.detail {
                Text(detail)
                    .font(WhoopType.caption(12))
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
            }
        }
    }
}

struct WhoopleDetailCoachCard: View {
    @Environment(\.colorScheme) private var colorScheme
    var message: String
    var action: (() -> Void)?

    var body: some View {
        Button { action?() } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(colorScheme == .dark ? 0.12 : 0.65))
                        .frame(width: 36, height: 36)
                    WhoopleMark(size: 14)
                }
                Text(message)
                    .font(WhoopType.body(14))
                    .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                    .multilineTextAlignment(.leading)
                    .lineLimit(4)
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color.white.opacity(colorScheme == .dark ? 0.07 : 0.55))
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .stroke(WhoopleRestyleLayout.sheetCardBorder, lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
        .disabled(action == nil)
    }
}

// MARK: - List / settings push pages (no hero gauge)

struct WhooplePushPageShell<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    var contextLine: String
    var content: () -> Content

    init(contextLine: String, @ViewBuilder content: @escaping () -> Content) {
        self.contextLine = contextLine
        self.content = content
    }

    var body: some View {
        WhoopleDetailScaffold(contextLine: contextLine) {
            EmptyView()
                .frame(height: 0)
        } content: {
            content()
        }
    }
}

/// Cream sheet with grouped white rows (settings-style).
struct WhoopleListPage<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    /// Uppercase navigation context (Whoople capsule); plain `String`, not `LocalizedStringKey`.
    var contextLine: String
    var content: () -> Content

    init(contextLine: String, @ViewBuilder content: @escaping () -> Content) {
        self.contextLine = contextLine
        self.content = content
    }

    var body: some View {
        WhooplePushPageShell(contextLine: contextLine) {
            VStack(alignment: .leading, spacing: WhoopleRestyleLayout.cardStackSpacing) {
                content()
            }
        }
        .navigationBarBackButtonHidden(true)
    }
}

extension View {
    /// Dark-toolbar Whoop pages become readable on the cream restyle canvas.
    func whoopleWhoopChromeText(_ colorScheme: ColorScheme) -> some View {
        environment(\.whoopleRestyleActive, true)
    }
}

#endif