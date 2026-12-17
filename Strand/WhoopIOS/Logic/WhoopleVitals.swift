import Foundation
import StrandAnalytics
import WhoopStore

/// The five overnight vitals shown by Health Monitor, each judged against the wearer's own baseline.
enum WhoopleVitals {
    struct Item: Equatable, Identifiable {
        let id: String
        let title: String
        let icon: String
        let valueText: String
        let status: WhoopleHealthRange.Status
    }

    static func items(day: DailyMetric?, fallback: DailyMetric?, baselines: ChargeBaselines.Resolved?) -> [Item] {
        let hrv = day?.avgHrv ?? fallback?.avgHrv
        let rhr = (day?.restingHr ?? fallback?.restingHr).map(Double.init)
        let resp = day?.respRateBpm ?? fallback?.respRateBpm
        let spo2 = day?.spo2Pct ?? fallback?.spo2Pct
        let temp = day?.skinTempDevC ?? fallback?.skinTempDevC
        func usable(_ b: BaselineState?) -> BaselineState? {
            guard let b, b.nValid >= 3 else { return nil }     // too few nights to define "normal"
            return b
        }
        let hb = usable(baselines?.hrv), rb = usable(baselines?.restingHR), pb = usable(baselines?.resp)
        return [
            Item(id: "resp", title: "RESP", icon: "lungs.fill",
                 valueText: resp.map { String(format: "%.0f", $0) } ?? WhoopleStress.missingValueText,
                 status: WhoopleHealthRange.status(value: resp, baseline: pb?.baseline, spread: pb?.spread)),
            Item(id: "spo2", title: "SPO₂", icon: "drop.fill",
                 valueText: spo2.map { String(format: "%.0f%%", $0) } ?? WhoopleStress.missingValueText,
                 status: WhoopleHealthRange.spo2Status(spo2)),
            Item(id: "rhr", title: "RHR", icon: "heart.fill",
                 valueText: rhr.map { String(format: "%.0f", $0) } ?? WhoopleStress.missingValueText,
                 status: WhoopleHealthRange.status(value: rhr, baseline: rb?.baseline, spread: rb?.spread)),
            Item(id: "hrv", title: "HRV", icon: "waveform.path.ecg",
                 valueText: hrv.map { String(format: "%.0f", $0) } ?? WhoopleStress.missingValueText,
                 status: WhoopleHealthRange.status(value: hrv, baseline: hb?.baseline, spread: hb?.spread)),
            Item(id: "temp", title: "TEMP", icon: "thermometer.medium",
                 valueText: temp.map { String(format: "%+.1f°", $0) } ?? WhoopleStress.missingValueText,
                 status: WhoopleHealthRange.skinTempStatus(deviationC: temp)),
        ]
    }
}
