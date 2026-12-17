#if os(iOS)
import SwiftUI
import StrandAnalytics
import StrandDesign
import WhoopStore

/// Restyled health metrics: BodyVitalSigns readings with personal baseline banding (Whoople cream shell).
struct WhoopleHealthMetricsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var repo: Repository

    @AppStorage(UnitPrefs.systemKey) private var unitSystemRaw = UnitSystem.metric.rawValue
    @AppStorage(UnitPrefs.skinTempDisplayKey) private var skinTempDisplayRaw = ""
    @AppStorage(UnitPrefs.temperatureKey) private var temperatureRaw = ""
    @State private var spo2CandidateByDay: [String: Double] = [:]
    @State private var hrvOverCountByDay: [String: Double] = [:]

    private var temperatureUnit: TemperatureUnit {
        let system = UnitSystem(rawValue: unitSystemRaw) ?? .metric
        return UnitPrefs.resolveTemperature(system: system, override: temperatureRaw)
    }

    private var readings: [BodyVitalReading] {
        BodyVitalSigns.readings(
            sourceRows: repo.vitalMetricRows,
            temperatureUnit: temperatureUnit,
            spo2CandidateByDay: spo2CandidateByDay,
            hrvOverCountByDay: hrvOverCountByDay,
            skinTempPreferred: SkinTempDisplay.Kind(rawValue: skinTempDisplayRaw) ?? .absolute
        )
    }

    var body: some View {
        WhoopleListPage(contextLine: "HEALTH METRICS") {
            WhoopleCreamCard {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Latest vitals")
                        .font(WhoopType.rowCaps(12))
                        .tracking(0.8)
                        .foregroundStyle(WhoopleRestyleCopy.caps(colorScheme))
                    if let dayLabel = BodyVitalSigns.latestDayLabel(readings) {
                        Text(dayLabel)
                            .font(WhoopType.caption(12))
                            .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
                    }
                }
            }

            ForEach(readings) { reading in
                WhoopleCreamCard {
                    vitalRow(reading)
                }
            }

            WhoopleCreamCard {
                Text("Once \(WhoopleBranding.displayName) has 14 nights of history, in-range compares each vital to your own baseline. Until then, typical adult ranges apply. Not medical advice.")
                    .font(WhoopType.caption(12))
                    .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .task(id: PuffinExperiment.spo2CandidateDisplayEnabled) {
            let ocPts = await repo.exploreSeries(key: "hrv_rr_overcount", source: "my-whoop", days: 14)
            hrvOverCountByDay = Dictionary(ocPts.map { ($0.day, $0.value) }, uniquingKeysWith: { a, _ in a })
            guard PuffinExperiment.spo2CandidateDisplayEnabled else {
                spo2CandidateByDay = [:]
                return
            }
            let pts = await repo.exploreSeries(key: "spo2_candidate", source: "my-whoop", days: 14)
            spo2CandidateByDay = Dictionary(pts.map { ($0.day, $0.value) }, uniquingKeysWith: { a, _ in a })
        }
    }

    private func vitalRow(_ reading: BodyVitalReading) -> some View {
        let accent: Color = {
            if reading.banding.band == .noData {
                return WhoopleRestylePalette.secondaryText(colorScheme)
            }
            if reading.banding.band == .outOfRange {
                return WhoopleRestylePalette.heroAmber
            }
            return whoopleRestyleAccent(for: reading.key)
        }()
        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: vitalIcon(reading.key))
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(accent)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 4) {
                Text(reading.label.uppercased())
                    .font(WhoopType.rowCaps(11))
                    .tracking(0.6)
                    .foregroundStyle(WhoopleRestyleCopy.caps(colorScheme))
                Text(reading.formattedValue ?? WhoopleRestyleCopy.noData)
                    .font(.system(size: 26, weight: .light, design: .rounded))
                    .foregroundStyle(WhoopleRestyleCopy.title(colorScheme))
                    .monospacedDigit()
                Text(reading.stateCaption)
                    .font(WhoopType.caption(11))
                    .foregroundStyle(WhoopleRestyleCopy.body(colorScheme))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }

    private func whoopleRestyleAccent(for key: String) -> Color {
        switch key {
        case "hrv": return WhoopleRestylePalette.accentCyan
        case "rhr": return WhoopleRestylePalette.ringStrain
        case "resp": return WhoopleRestylePalette.ringSleep
        case "spo2", "spo2raw": return WhoopleRestylePalette.accentCyan
        case "skin": return WhoopleRestylePalette.ringRecovery
        default: return WhoopleRestylePalette.accentCyan
        }
    }

    private func vitalIcon(_ key: String) -> String {
        switch key {
        case "hrv": return "waveform.path.ecg"
        case "rhr": return "heart.fill"
        case "resp": return "lungs.fill"
        case "spo2", "spo2raw": return "drop.fill"
        case "skin": return "thermometer.medium"
        default: return "heart.text.square"
        }
    }
}

#endif