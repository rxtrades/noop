#if os(iOS)
import SwiftUI
import StrandDesign

/// One input to a score, shown against the wearer's own baseline. `score == nil` means no data (shown as "—", never guessed).
struct WhoopContributor: Identifiable {
    let id = UUID()
    let name: String
    let valueText: String
    let detail: String?
    let score: Double?

    init(name: String, valueText: String, detail: String? = nil, score: Double?) {
        self.name = name; self.valueText = valueText; self.detail = detail; self.score = score
    }

    /// Value vs the wearer's baseline, scored by `WhoopleContributors`.
    static func vsBaseline(name: String, value: Double?, baseline: Double?, higherIsBetter: Bool,
                           format: (Double) -> String, unit: String = "") -> WhoopContributor {
        guard let value else { return .init(name: name, valueText: "—", detail: "No reading", score: nil) }
        guard let baseline, baseline > 0 else {
            return .init(name: name, valueText: format(value) + unit, detail: "Baseline still building", score: nil)
        }
        return .init(name: name, valueText: format(value) + unit,
                     detail: "Baseline \(format(baseline))\(unit)",
                     score: WhoopleContributors.score(value: value, baseline: baseline, higherIsBetter: higherIsBetter))
    }
}

struct WhoopContributorsCard: View {
    let title: String
    let items: [WhoopContributor]

    private static func color(_ l: WhoopleContributors.Level) -> Color {
        switch l {
        case .optimal: return WhoopIOSDesign.recoveryGreen
        case .good: return WhoopIOSDesign.strainBlue
        case .fair: return WhoopIOSDesign.recoveryYellow
        case .attention: return WhoopIOSDesign.recoveryRed
        }
    }

    private static func word(_ l: WhoopleContributors.Level) -> String {
        switch l {
        case .optimal: return "Optimal"
        case .good: return "Good"
        case .fair: return "Fair"
        case .attention: return "Needs attention"
        }
    }

    var body: some View {
        WhoopCard {
            VStack(alignment: .leading, spacing: 14) {
                Text(title.uppercased())
                    .font(WhoopType.rowCaps(12)).tracking(0.8)
                    .foregroundStyle(WhoopIOSDesign.textSecondary)
                ForEach(items) { item in row(item) }
            }
        }
    }

    private func row(_ item: WhoopContributor) -> some View {
        let level = item.score.map(WhoopleContributors.level(forScore:))
        let tint = level.map(Self.color) ?? WhoopIOSDesign.textTertiary
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(item.name).font(WhoopType.body(14)).foregroundStyle(WhoopleRestylePalette.ink)
                Spacer()
                Text(item.valueText).font(WhoopType.metric(17)).foregroundStyle(WhoopleRestylePalette.ink).monospacedDigit()
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(WhoopIOSDesign.ringTrack)
                    if let s = item.score {
                        Capsule().fill(tint).frame(width: max(6, g.size.width * s))
                    }
                }
            }
            .frame(height: 6)
            HStack {
                Text(item.detail ?? "").font(WhoopType.caption(11)).foregroundStyle(WhoopIOSDesign.textTertiary)
                Spacer()
                Text(level.map(Self.word) ?? "No data").font(WhoopType.caption(11)).foregroundStyle(tint)
            }
        }
    }
}
#endif
