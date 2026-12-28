#if os(iOS)
import SwiftUI
import UIKit
import StrandDesign
import StrandAnalytics
import WhoopStore

// MARK: - Active source (Home follows the device the user is actually using)

struct WhoopleActiveSource: Equatable {
    enum Kind: Equatable { case whoop, oura, other, none }
    var kind: Kind
    var name: String
    var lastSeenAt: Int?

    /// Only a WHOOP strap (or no device at all) can be "not connected" in the BLE sense. An Oura ring or an
    /// imported source syncs in bursts, so a missing live link is normal and must not nag.
    var expectsLiveLink: Bool { kind == .whoop }

    @MainActor static func resolve(registry: DeviceRegistry?) -> WhoopleActiveSource {
        guard let registry, let d = registry.devices.first(where: { $0.id == registry.activeDeviceId })
                ?? registry.devices.first(where: { $0.status == .active }) else {
            return .init(kind: .none, name: "", lastSeenAt: nil)
        }
        let kind: Kind = SourceIdentity.isWhoop(d) ? .whoop : (DeviceBrandCatalog.isOura(d.id) ? .oura : .other)
        return .init(kind: kind, name: WhoopleBranding.sanitizeDisplayName(d.displayName),
                     lastSeenAt: d.lastSeenAt > 0 ? d.lastSeenAt : nil)
    }

    /// "synced 3h ago" style text for non-live sources.
    var lastSeenText: String? {
        guard let t = lastSeenAt else { return nil }
        let f = RelativeDateTimeFormatter(); f.unitsStyle = .abbreviated
        return f.localizedString(for: Date(timeIntervalSince1970: TimeInterval(t)), relativeTo: Date())
    }
}

// MARK: - Sleep plan provider (Smart Alarm's wake time + need, real debt ledger)

enum WhoopleSleepPlanProvider {
    @MainActor static func plan(repo: Repository, now: Date = Date()) -> WhoopleSleepPlan {
        let cal = Calendar.current
        let tomorrow = cal.date(byAdding: .day, value: 1, to: now) ?? now
        let wake = WindDownNudge.wakeMinutes(forWeekday: cal.component(.weekday, from: tomorrow))
        let series = repo.days.map { (day: $0.day, totalSleepMin: $0.totalSleepMin) }
        let eff = WhoopleSleepPlanner.normalizedEfficiency(repo.days.suffix(7).map(\.efficiency))
        return WhoopleSleepPlanner.plan(series: series,
                                        baseNeedHours: Double(WindDownNudge.sleepNeedMinutes) / 60,
                                        wakeMinutes: wake, efficiency: eff,
                                        windDownLeadMin: WindDownNudge.leadMinutes)
    }
}

// MARK: - Daily briefing

struct WhoopBriefingCard: View {
    let briefing: WhoopleBriefing
    let currentStrainFraction: Double
    let effortScale: EffortScale
    var onShare: () -> Void

    private var tint: Color {
        switch briefing.verdict {
        case .primed: return WhoopIOSDesign.recoveryGreen
        case .moderate: return WhoopIOSDesign.recoveryYellow
        case .rest: return WhoopIOSDesign.recoveryRed
        case .building: return WhoopIOSDesign.textSecondary
        }
    }

    private func targetText(_ lo: Double, _ hi: Double) -> String {
        if effortScale == .whoop { return String(format: "%.1f–%.1f", lo * 21, hi * 21) }
        return "\(Int((lo * 100).rounded()))–\(Int((hi * 100).rounded()))"
    }

    var body: some View {
        WhoopCard(raised: true) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Circle().fill(tint).frame(width: 9, height: 9)
                    Text("DAILY BRIEFING").font(WhoopType.caption(10)).tracking(1.0).foregroundStyle(WhoopIOSDesign.textSecondary)
                    Spacer()
                    Button(action: onShare) {
                        Image(systemName: "square.and.arrow.up").font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(WhoopIOSDesign.textSecondary).frame(width: 32, height: 28)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Share daily summary")
                }
                Text(briefing.headline).font(WhoopType.title(22)).foregroundStyle(WhoopleRestylePalette.ink)
                Text(briefing.body).font(WhoopType.body(14)).foregroundStyle(WhoopIOSDesign.textBody)
                    .fixedSize(horizontal: false, vertical: true)
                if let lo = briefing.strainLowFraction, let hi = briefing.strainHighFraction {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("EFFORT TARGET").font(WhoopType.caption(10)).tracking(0.8).foregroundStyle(WhoopIOSDesign.textSecondary)
                            Spacer()
                            Text(targetText(lo, hi)).font(WhoopType.cardTitle(14)).foregroundStyle(WhoopleRestylePalette.ink).monospacedDigit()
                        }
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(WhoopIOSDesign.ringTrack)
                                Capsule().fill(tint.opacity(0.28))
                                    .frame(width: g.size.width * (hi - lo))
                                    .offset(x: g.size.width * lo)
                                Capsule().fill(WhoopIOSDesign.strainBlue)
                                    .frame(width: max(6, g.size.width * min(max(currentStrainFraction, 0), 1)))
                            }
                        }
                        .frame(height: 8)
                    }
                    .padding(.top, 2)
                }
            }
        }
    }
}

// MARK: - Tonight's sleep (real planner)

struct WhoopTonightSleepCard: View {
    let plan: WhoopleSleepPlan

    var body: some View {
        WhoopCard {
            VStack(alignment: .leading, spacing: 12) {
                NavigationLink(value: TabRoute.sleep) {
                    VStack(alignment: .leading, spacing: 12) {
                        WhoopSectionHeader("Tonight's Sleep", showsChevron: true)
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("RECOMMENDED BEDTIME").font(WhoopType.caption()).tracking(0.8)
                                    .foregroundStyle(WhoopIOSDesign.textSecondary)
                                HStack(spacing: 6) {
                                    Image(systemName: "sunset.fill").foregroundStyle(WhoopIOSDesign.recoveryYellow)
                                    Text(WhoopleSleepPlanner.clockLabel(minutes: plan.targetBedtimeMin))
                                        .font(WhoopType.metric(28)).foregroundStyle(WhoopleRestylePalette.ink).monospacedDigit()
                                }
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 4) {
                                Text(WhoopleSleepPlanner.durationLabel(minutes: plan.needMin))
                                    .font(WhoopType.metric(22)).foregroundStyle(WhoopleRestylePalette.ink).monospacedDigit()
                                Text("SLEEP NEED").font(WhoopType.caption()).foregroundStyle(WhoopIOSDesign.textSecondary)
                            }
                        }
                        if plan.isDebt {
                            Label("\(WhoopleSleepPlanner.durationLabel(minutes: plan.debtMin)) sleep debt added to tonight's need",
                                  systemImage: "moon.zzz.fill")
                                .font(WhoopType.caption(12)).foregroundStyle(WhoopIOSDesign.sleepBlue)
                        }
                    }
                }
                .buttonStyle(.plain)
                NavigationLink { SmartAlarmView() } label: {
                    HStack {
                        Image(systemName: "alarm")
                        Text("EDIT ALARM").font(WhoopType.labelCaps()).tracking(1)
                    }
                    .foregroundStyle(WhoopIOSDesign.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(WhoopIOSDesign.surfaceList))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Health monitor (real range per vital)

struct WhoopHealthMonitorSummary: View {
    let items: [WhoopleVitals.Item]
    var body: some View {
        let s = WhoopleHealthRange.summarize(items.map(\.status))
        HStack(spacing: 8) {
            Image(systemName: s.allInRange ? "checkmark.square.fill" : (s.label == "NO DATA" ? "minus.square" : "exclamationmark.square.fill"))
                .foregroundStyle(s.allInRange ? WhoopIOSDesign.recoveryGreen : (s.label == "NO DATA" ? WhoopIOSDesign.textTertiary : WhoopIOSDesign.stressHigh))
                .font(.system(size: 18, weight: .semibold))
            VStack(alignment: .leading, spacing: 2) {
                Text(s.label).font(.system(size: 10, weight: .bold)).tracking(1)
                    .foregroundStyle(s.allInRange ? WhoopIOSDesign.recoveryGreen : (s.label == "NO DATA" ? WhoopIOSDesign.textSecondary : WhoopIOSDesign.stressHigh))
                Text(s.detail).font(WhoopType.caption()).foregroundStyle(WhoopIOSDesign.textSecondary)
            }
        }
    }
}

// MARK: - Share card (rendered locally to an image)

struct WhoopShareCardView: View {
    let dayLabel: String
    let recovery: Double?
    let sleep: Double?
    let strainText: String
    let strainFraction: Double
    let headline: String
    let streak: Int

    var body: some View {
        ZStack {
            WhoopleRestylePalette.cream
            VStack(spacing: 26) {
                HStack {
                    WhoopleWordmark(size: 18)
                    Spacer()
                    Text(dayLabel.uppercased()).font(WhoopType.labelCaps(12)).tracking(1.2).foregroundStyle(WhoopIOSDesign.textSecondary)
                }
                Spacer(minLength: 0)
                HStack(spacing: 22) {
                    ring("SLEEP", sleep.map { "\(Int($0.rounded()))%" } ?? "—", (sleep ?? 0) / 100, WhoopIOSDesign.sleepBlue)
                    ring("RECOVERY", recovery.map { "\(Int($0.rounded()))%" } ?? "—", (recovery ?? 0) / 100, WhoopIOSDesign.recoveryAccent(score: recovery))
                    ring("EFFORT", strainText, strainFraction, WhoopIOSDesign.strainBlue)
                }
                Text(headline).font(WhoopType.title(26)).foregroundStyle(WhoopleRestylePalette.ink).multilineTextAlignment(.center)
                if streak > 0 {
                    Label("\(streak)-day streak", systemImage: "flame.fill")
                        .font(WhoopType.cardTitle(15)).foregroundStyle(WhoopIOSDesign.streakFlame)
                }
                Spacer(minLength: 0)
                Text("Computed on my iPhone · no cloud").font(WhoopType.caption(11)).foregroundStyle(WhoopIOSDesign.textTertiary)
            }
            .padding(28)
        }
        .frame(width: 360, height: 450)
    }

    private func ring(_ label: String, _ value: String, _ frac: Double, _ tint: Color) -> some View {
        VStack(spacing: 10) {
            ZStack {
                Circle().stroke(WhoopIOSDesign.ringTrack, lineWidth: 9)
                Circle().trim(from: 0, to: min(max(frac, 0), 1)).stroke(tint, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text(value).font(WhoopType.ringValue(22)).foregroundStyle(WhoopleRestylePalette.ink).minimumScaleFactor(0.6)
            }
            .frame(width: 88, height: 88)
            Text(label).font(WhoopType.caption(10)).tracking(0.9).foregroundStyle(WhoopIOSDesign.textSecondary)
        }
    }
}

struct WhoopShareSheet: View {
    let card: WhoopShareCardView
    @Environment(\.dismiss) private var dismiss
    @State private var image: UIImage?

    var body: some View {
        VStack(spacing: 20) {
            Text("DAILY SUMMARY").font(WhoopType.labelCaps(13)).tracking(1.4).foregroundStyle(WhoopleRestylePalette.ink).padding(.top, 20)
            card.clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous)).shadow(radius: 12)
            if let image {
                ShareLink(item: Image(uiImage: image),
                          preview: SharePreview("Whoople daily summary", image: Image(uiImage: image))) {
                    Text("SHARE IMAGE").font(WhoopType.labelCaps(13)).tracking(1).foregroundStyle(.black)
                        .frame(maxWidth: .infinity).padding(.vertical, 14).background(Capsule().fill(Color.white))
                }
                .padding(.horizontal, 24)
            }
            Button("Done") { dismiss() }.foregroundStyle(WhoopIOSDesign.textSecondary)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .background(WhoopIOSDesign.bgBase.ignoresSafeArea())
        .task {
            let r = ImageRenderer(content: card)
            r.scale = 3
            image = r.uiImage
        }
    }
}
#endif
